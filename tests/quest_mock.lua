-- A separate session with a player journal and several independent NPCs.
-- Nothing is selected for the Interact Key or hard target.
local units, journal = {}, {}
local q = { units = units, scans = 0 }
QA.quest = q
local function unitInfo(u)
    return units[u] or (u == "softinteract" and q.interact or nil)
end

function q.setJournal(entries)
    journal = entries
    for i, entry in ipairs(entries) do entry.questLogIndex = i end
end
function C_QuestLog.GetNumQuestLogEntries()
    q.scans = q.scans + 1
    local total=0
    for _,entry in ipairs(journal) do if not entry.isHeader then total=total+1 end end
    return #journal, q.totalQuests or total
end
function C_QuestLog.GetInfo(i) return journal[i] end
local function byID(id)
    for _, entry in ipairs(journal) do
        if entry.questID == id then return entry end
    end
    return q.collapsed and q.collapsed[id]
end
function C_QuestLog.GetQuestObjectives(id)
    local entry = byID(id)
    return entry and entry.objectives
end
function C_QuestLog.IsComplete(id) return (byID(id) or {}).complete or false end
function C_QuestLog.IsFailed(id) return (byID(id) or {}).failed or false end
function C_QuestLog.GetLogIndexForQuestID(id) return (byID(id) or {}).questLogIndex end
function C_QuestLog.GetTitleForQuestID(id) return (byID(id) or {}).title end
function C_QuestLog.IsOnQuest(id) return byID(id) ~= nil end
function GetNumQuestLeaderBoards(i) return #(journal[i].objectives or {}) end
function GetQuestLogLeaderBoard(j,i)
    local objective = journal[i].objectives[j]
    return objective.text, objective.type, objective.finished
end
function C_QuestLog.UnitIsRelatedToActiveQuest(u) return unitInfo(u) and unitInfo(u).related == true or false end
C_TooltipInfo.GetUnit = function(u)
    local node = unitInfo(u)
    if node and not node.noTooltip then
        return {type=Enum.TooltipDataType.Unit,lines=node.lines, guid=UnitGUID(u)}
    end
end
Enum.TooltipDataLineType.QuestPlayer = 18

function q.add(unit, id, name, lines, reuse)
    local plate = reuse or CreateFrame("Frame",nil,UIParent)
    if not reuse then
        plate.UnitFrame = CreateFrame("Frame",nil,plate)
        plate.UnitFrame.name = plate.UnitFrame:CreateFontString(nil,"OVERLAY")
        plate.UnitFrame.healthBar = CreateFrame("StatusBar",nil,plate.UnitFrame)
    end
    plate.unitToken, plate.namePlateUnitToken, plate.UnitFrame.unit = unit, unit, unit
    plate:Show()
    local x = 220 + 170 * tonumber(unit:match("%d+"))
    QA.box(plate,x,330,x+150,360)
    QA.box(plate.UnitFrame,x,330,x+150,360)
    QA.box(plate.UnitFrame.healthBar,x,330,x+150,344)
    QA.box(plate.UnitFrame.name,x+15,346,x+135,360)
    plate.UnitFrame.name:SetText(name)
    units[unit] = { id=id, name=name, plate=plate, lines=lines or {}, related=true,
        attackable=true, guid="Creature-0-1-99-123-"..id.."-"..unit:match("%d+") }
    return units[unit]
end
function q.remove(unit)
    QA.fire("NAME_PLATE_UNIT_REMOVED",unit)
    local node=units[unit]
    units[unit]=nil
    if node then node.plate:Hide() end
end
function UnitExists(u) return unitInfo(u) ~= nil end
function UnitGUID(u) return unitInfo(u) and unitInfo(u).guid end
function UnitName(u)
    if u=="player" then return "Ilya" end
    return unitInfo(u) and unitInfo(u).name
end
function GetUnitName(u,withRealm)
    if u=="player" and withRealm then return "Ilya-Ironforge" end
    return UnitName(u)
end
function IsInInstance() return q.inInstance == true end
function UnitIsUnit(a,b) return unitInfo(a) ~= nil and unitInfo(a) == unitInfo(b) end
function UnitIsPlayer(u) return units[u] and units[u].player == true or false end
function UnitPlayerControlled(u) return units[u] and units[u].playerControlled == true or false end
function UnitIsDead(u) return units[u] and units[u].dead == true or false end
UnitIsDeadOrGhost = UnitIsDead
function UnitCanAttack(a,b) return a == "player" and units[b] and units[b].attackable end
function UnitIsGameObject(u) return unitInfo(u) and unitInfo(u).object or false end
C_NamePlate.GetNamePlateForUnit = function(u) return unitInfo(u) and unitInfo(u).plate end
C_NamePlate.GetNamePlates = function()
    local plates = {}
    for _, node in pairs(units) do plates[#plates+1] = node.plate end
    return plates
end
function GetQuestLogIndexByID(id) return C_QuestLog.GetLogIndexForQuestID(id) end
