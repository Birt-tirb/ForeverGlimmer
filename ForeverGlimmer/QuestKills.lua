local _, ns = ...
local byID, byTitle, killNames, checked = {}, {}, {}, {}
local incompleteLog = false
local pendingData = {}
local requested = {}
-- Feathers for Binding's first objective is 20 Pristine Shriekling Feathers
-- (item 265140), dropped by Shadowgale Shrieklings (creature 256092).
local featherQuest = 94486
local needsFeathers = false
-- Bugged uses a different objective name for the two Valanaar Skyhoppers.
local buggedQuest = 93949
local needsSkyhoppers = false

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
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[%w_]+:", ""):gsub("|r", "")
        :gsub("|H.-|h%[(.-)%]|h", "%1"):gsub("|H.-|h(.-)|h", "%1")
        :gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("%s+", " ")
        :match("^%s*(.-)%s*$")
    if text ~= "" then return text:lower() end
end

-- The tooltip and journal can put the progress before or after the label.
local function objectiveKey(text)
    local key = plain(text)
    if not key then return end
    key = key:gsub("^%-%s*", "")
    local have, need, name = key:match("^(%d+)%s*/%s*(%d+)%s*[:%-]?%s*(.*)$")
    if not name then
        name, have, need = key:match("^(.-)%s*:?%s*(%d+)%s*/%s*(%d+)$")
    end
    key = name or key
    local complete = need ~= nil and tonumber(need) > 0 and tonumber(have) >= tonumber(need)
    return key ~= "" and key or nil, complete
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
    if restricted(done) or restricted(have) or restricted(need) then return nil end
    return not done and not (type(need) == "number" and need > 0 and type(have) == "number" and have >= need)
end

-- Bound retries per missing quest, even when no load result arrives.
local delays = {3, 6}
local function requestData(log, id)
    local previous = requested[id]
    if not log.RequestLoadQuestByID or (previous and not previous.ready) then return end
    local ticket = {attempt = previous and previous.attempt + 1 or 1}
    requested[id] = ticket
    local delay = delays[ticket.attempt]
    if delay then
        C_Timer.After(delay, function()
            if requested[id] ~= ticket or not pendingData[id] then return end
            ticket.ready = true
            ns.QueueQuestRefresh()
        end)
    end
    pcall(log.RequestLoadQuestByID, id)
end

local function cacheQuest(info, fromTooltip)
    local id = info.questID
    if restricted(id) or type(id) ~= "number" or id <= 0 then return end
    local log = C_QuestLog
    if checked[id] then return end
    checked[id] = true
    -- Remember excluded IDs too. An unrelated collapsed heading can enable
    -- lazy loading by tooltip, where IsOnQuest also includes hidden quests.
    if restricted(info.isHidden) or info.isHidden then
        checked[id] = "hidden"
        return
    end
    if read(log.IsComplete, id) or read(log.IsFailed, id) then return end
    local objectives = read(log.GetQuestObjectives, id)
    if type(objectives) ~= "table" then
        -- Wait for quest data to arrive without repeatedly asking per plate.
        incompleteLog = true
        pendingData[id] = true
        checked[id] = fromTooltip == true
        requestData(log, id)
        return
    end
    requested[id] = nil
    pendingData[id] = nil
    ns.CacheQuestObjects(info, objectives)
    local types = Enum and Enum.QuestObjectiveType or {}
    local monster, item = types.Monster or 0, types.Item or 1
    local matches = {}
    for slot, obj in ipairs(objectives) do
        if not restricted(obj) and type(obj) == "table" and not restricted(obj.type)
            and not restricted(obj.objectiveType) and incomplete(obj.finished, obj.numFulfilled, obj.numRequired) then
            local kind, exact = obj.type, obj.objectiveType
            local isKill = (kind == "monster" or (kind == nil and exact == monster))
                and (exact == nil or exact == monster)
            local isItem = (kind == "item" or (kind == nil and exact == item))
                and (exact == nil or exact == item)
            local key, complete = objectiveKey(obj.text)
            if id == buggedQuest and slot == 1 and isKill and obj.numRequired == 8 and not complete
                and (obj.finished == false or (type(obj.numFulfilled) == "number" and obj.numFulfilled >= 0)) then
                needsSkyhoppers = true
                if key then matches[key] = true end
            end
            if id == featherQuest and slot == 1 and isItem and obj.numRequired == 20 and not complete
                and (obj.finished == false or (type(obj.numFulfilled) == "number" and obj.numFulfilled >= 0)) then
                needsFeathers = true
            end
            if key and not complete then
                if isItem then
                    -- The item name identifies a drop source only when the
                    -- same objective is also on this particular mob's tooltip.
                    matches[key] = true
                elseif isKill then
                    local name = namedKill(key)
                    if name or not scriptedCredit(key) then matches[key] = true end
                    if name then killNames[name] = true end
                end
            end
        end
    end
    if next(matches) or (id == featherQuest and needsFeathers)
        or (id == buggedQuest and needsSkyhoppers) then byID[id] = matches end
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
    needsFeathers = false
    needsSkyhoppers = false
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
            cacheQuest(info)
        end
    end
    if not restricted(total) and type(total) == "number" and seen < total then
        incompleteLog = true
        -- These known sources can have no quest tooltip. Look up journal
        -- membership even when their zone heading is collapsed.
        local function cacheCollapsedQuest(id)
            if not checked[id] and read(log.IsOnQuest, id) == true then cacheQuest({questID=id}, true) end
        end
        cacheCollapsedQuest(featherQuest)
        cacheCollapsedQuest(buggedQuest)
        for id in pairs(ns.PickupSources) do cacheCollapsedQuest(id) end
        -- Check membership only during an incomplete journal scan, never per plate.
        for id in pairs(ns.QuestSources or {}) do
            if not ns.PickupSources[id] then cacheCollapsedQuest(id) end
        end
    end
end

function ns.IsHiddenQuest(id)
    return checked[id] == "hidden"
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

local function questTooltip(lines, knownObjectives)
    local types = Enum and Enum.TooltipDataLineType
    if not types then return knownObjectives ~= nil, false end
    local matches, own, hadQuest = nil, true, false
    for _, line in ipairs(lines) do
        if restricted(line) or type(line) ~= "table" or restricted(line.type) then
            -- We can't attribute subsequent progress until a fresh quest
            -- title appears. Independent journal and creature-ID evidence
            -- survives an unreadable tooltip row.
            matches, own, hadQuest = nil, false, true
        elseif line.type == types.QuestTitle then
            matches, own, hadQuest = titleObjectives(line), true, true
        elseif line.type == types.QuestPlayer then
            own, hadQuest = ns.IsOwnQuestTooltipPlayer(line), true
        elseif line.type == types.QuestObjective then
            hadQuest = true
            if matches and own then
                local key, complete = objectiveKey(line.leftText)
                if matches[key] then
                    local remaining = incomplete(line.completed, line.numFulfilled, line.numRequired)
                    if not complete and remaining then return true, true end
                    -- The live tooltip can finish before the journal refresh.
                    if matches == knownObjectives and (complete or remaining == false) then knownObjectives = nil end
                end
            end
        end
    end
    return knownObjectives ~= nil, hadQuest
end

local function matchesObjective(unit)
    local knownObjectives
    if needsFeathers or needsSkyhoppers then
        local guid = read(UnitGUID, unit)
        local npc = type(guid) == "string" and guid:match("^Creature%-[^%-]+%-[^%-]+%-[^%-]+%-[^%-]+%-(%d+)%-")
        if needsFeathers and npc == "256092" then
            knownObjectives = byID[featherQuest]
        elseif needsSkyhoppers and (npc == "251727" or npc == "251314") then
            knownObjectives = byID[buggedQuest]
        end
    end
    local info = read(C_TooltipInfo and C_TooltipInfo.GetUnit, unit)
    if type(info) == "table" then
        if restricted(info.lines) then return knownObjectives ~= nil end
        if type(info.lines) == "table" then
            local matches, found = questTooltip(info.lines, knownObjectives)
            if matches or found then return matches end
        end
    end
    if knownObjectives then return true end
    -- An outdoor nameplate can arrive before its quest lines. Only use a
    -- complete, explicit kill name together with the client's own quest flag.
    local name = plain(read(UnitName, unit))
    if name and killNames[name] and read(IsInInstance) == false then
        return read(C_QuestLog.UnitIsRelatedToActiveQuest, unit) == true
    end
    return false
end

function ns.IsQuestKillUnit(unit)
    if not ns.HasQuestKills() or restricted(unit) or type(unit) ~= "string" then return false end
    if read(UnitExists, unit) ~= true or read(UnitIsPlayer, unit) ~= false
        or read(UnitIsDeadOrGhost or UnitIsDead, unit) ~= false
        or read(UnitCanAttack, "player", unit) ~= true then return false end
    if read(UnitPlayerControlled, unit) == true or read(UnitIsGameObject, unit) == true then return false end
    -- Only living hostile NPCs need occasional follow-up tooltip reads.
    return matchesObjective(unit), true
end
