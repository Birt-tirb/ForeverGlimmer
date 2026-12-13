-- Each case uses the real plate events and a simulated clock. Changes to
-- tooltip rows do not send a second nameplate or journal event.
local q, lt = QA.quest, Enum.TooltipDataLineType
local count = 0
local function check(name, body)
    local ok, err = pcall(body)
    assert(ok, "quest refresh ["..name.."] "..tostring(err))
    count = count + 1
end
local function quest(id, label, need)
    return {questID=id, title=label, objectives={{
        type="item", text=label..": 1/"..need, numFulfilled=1, numRequired=need, finished=false,
    }}}
end
local function lines(entry)
    return {{type=lt.QuestTitle, id=entry.questID, leftText=entry.title},
        {type=lt.QuestObjective, leftText=entry.objectives[1].text}}
end
local function visible()
    local n = 0
    for _, frame in ipairs(QA.frames) do
        if frame:IsVisible() and type(frame.name) == "string" and frame.name:match("^ForeverGlimmerQuestKillMarker") then
            n = n + 1
        end
    end
    return n
end
local pelt = quest(104, "Wolf Pelt", 4)
q.setJournal({pelt})
local unit = "nameplate1"
local mob = q.add(unit, 7654, "Pelt Scavenger", {})
local reads, get = 0, C_TooltipInfo.GetUnit
C_TooltipInfo.GetUnit = function(u)
    if q.units[u] then reads = reads + 1 end
    return get(u)
end
QA.fire("ADDON_LOADED", "ForeverGlimmer")
QA.fire("PLAYER_LOGIN")
QA.advance(2)
check("item source appears after initial retries without a journal rescan", function()
    local scans = q.scans
    assert(visible() == 0)
    mob.lines = lines(pelt)
    QA.advance(2)
    assert(visible() == 1 and q.scans == scans)
end)
check("completed tooltip clears a settled marker", function()
    mob.lines[2].leftText = "4/4 Wolf Pelt"
    QA.advance(2)
    assert(visible() == 0)
end)
check("background reads pause in combat and resume after combat", function()
    QA.setCombat(true)
    QA.fire("PLAYER_REGEN_DISABLED")
    QA.advance(2)
    local before = reads
    mob.lines = lines(pelt)
    QA.advance(4)
    assert(reads == before and visible() == 0)
    QA.setCombat(false)
    QA.fire("PLAYER_REGEN_ENABLED")
    assert(visible() == 1)
end)
check("quest category toggle stops background reads", function()
    NS.SetCategory("quest", false)
    local before = reads
    QA.advance(4)
    assert(reads == before and visible() == 0)
    NS.SetCategory("quest", true)
    assert(visible() == 1)
end)
check("disabled addon defers journal work until re-enabled", function()
    NS.SetEnabled(false)
    local scans, before = q.scans, reads
    q.setJournal({})
    QA.fire("QUEST_LOG_UPDATE")
    QA.advance(4)
    assert(reads == before and q.scans == scans and visible() == 0)
    NS.SetEnabled(true)
    assert(visible() == 0 and not NS.HasQuestKills())
end)
check("collapsed heading cannot re-admit an explicitly hidden quest", function()
    local other = quest(110, "Snow Tuft", 5)
    pelt.isHidden = true
    q.setJournal({pelt, {title="Elsewhere", isHeader=true}})
    q.totalQuests, q.collapsed = 2, {[110]=other}
    QA.fire("QUEST_LOG_UPDATE")
    QA.advance(4)
    assert(not NS.IsQuestKillUnit(unit) and visible() == 0)
    assert(not NS.QuestKillDataPending(pelt.questID))
    mob.lines = lines(other)
    QA.advance(2)
    assert(visible() == 1, "the other collapsed quest still counts")
    q.totalQuests, q.collapsed, pelt.isHidden = nil, nil, nil
end)
check("known creature fallback respects the hidden journal flag", function()
    local feather = quest(94486, "Pristine Shriekling Feather", 20)
    feather.isHidden = true
    q.setJournal({feather})
    q.totalQuests = 2
    mob.lines, mob.guid = {}, "Creature-0-1-99-123-256092-01"
    QA.fire("QUEST_LOG_UPDATE")
    QA.advance(2)
    assert(not NS.IsQuestKillUnit(unit) and visible() == 0)
    feather.isHidden = false
    QA.fire("QUEST_LOG_UPDATE")
    QA.advance(2)
    assert(visible() == 1)
    q.totalQuests = nil
end)
check("background reads stay bounded and reach every eligible nameplate", function()
    q.setJournal({pelt})
    for i=2,20 do q.add("nameplate"..i, 7654, "Pelt Scavenger", {}) end
    QA.fire("QUEST_LOG_UPDATE")
    QA.advance(2)
    for _, node in pairs(q.units) do node.lines = lines(pelt) end
    local scans = q.scans
    for i=1,25 do
        local before = reads
        QA.advance(0.2)
        assert(reads - before <= 2, "too many tooltip reads in a single tick")
    end
    assert(visible() == 20 and q.scans == scans)
    for i=1,20 do q.remove("nameplate"..i) end
    local before = reads
    QA.advance(4)
    assert(visible() == 0 and reads == before)
end)
return count
