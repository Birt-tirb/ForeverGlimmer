-- Coldridge Valley regression: the object has a plain hand cursor even
-- though the player's journal requires it. No group member or NPC is targeted.
local q = QA.quest
local lt = Enum.TooltipDataLineType
local count = 0
local function check(name, body)
    local ok, message = pcall(body)
    assert(ok, name .. ": " .. tostring(message))
    count = count + 1
end
local function objective(kind, text, have, need)
    return {type=kind, text=text, numFulfilled=have, numRequired=need, finished=have >= need}
end
local names = {"Felix's Box", "Felix's Chest", "Felix's Bucket of Bolts"}
local ids = {148499, 178084, 178085}
local felix = {questID=3361, title="A Refugee's Quandary", objectives={}}
for i, name in ipairs(names) do felix.objectives[i] = objective("item", "0/1 " .. name, 0, 1) end
local whelps = {questID=182, title="The Troll Cave",
    objectives={objective("monster", "0/14 Frostmane Troll Whelp slain", 0, 14)}}
local scripted = {questID=982041, title="Recover the Ledger",
    objectives={objective("item", "Quartermaster's Ledger: 0/3", 0, 3)}}
local listed = {felix,whelps,scripted}
local function journal(entries, event)
    q.setJournal(entries)
    QA.fire(event or "QUEST_LOG_UPDATE")
    QA.advance(.5)
end
q.setJournal(listed)
QA.fire("ADDON_LOADED", "ForeverGlimmer")
QA.fire("PLAYER_LOGIN")
QA.fire("PLAYER_ENTERING_WORLD")

local function selectObject(id, name, caption, label)
    local unit = "nameplate1"
    if q.units[unit] then q.remove(unit) end
    local node = q.add(unit, id or 0, name, {})
    node.related, node.object, node.attackable = false, true, false
    node.guid = id and ("GameObject-0-1-99-123-" .. id .. "-01") or nil
    node.plate.UnitFrame.name:SetText(label or name)
    node.noTooltip = caption == nil
    if caption then node.lines = {{type=0,leftText=caption}} end
    q.interact = node
    QA.fire("NAME_PLATE_UNIT_ADDED", unit)
    QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
    QA.advance(.4)
    return node
end
function SetUnitCursorTexture(texture, unit)
    texture:SetTexture(nil)
    if q.interact and (unit == "nameplate1" or unit == "softinteract") then
        texture:SetAtlas(q.interact.cursor or "cursor_interact_32")
        return true
    end
    return false
end
local function verifyCategory(expected)
    local kind, plate = NS.Detect()
    assert(kind == expected, "wanted "..expected..", game object classified "..tostring(kind))
    assert(plate == q.interact.plate and ForeverGlimmerMarker:IsVisible())
    assert(ForeverGlimmerMarker.children[1]:GetTexture() == NS.IconPath(expected), "live marker didn't update")
end

local logID = 694934
local function warmth(have)
    return {questID=99159, title="Finding Warmth", objectives={
        objective("item",have.."/14 Mostly Dry Firewood",have,14)}}
end
check("The Perfect Stout marks Shimmerweed Baskets before hover until six are collected",function()
    local stout = {questID=315,title="The Perfect Stout",objectives={objective("item","0/6 Shimmerweed",0,6)}}
    journal({stout})
    selectObject(276,nil)
    verifyCategory("quest")
    selectObject(nil,"Shimmerweed Basket")
    verifyCategory("quest")
    selectObject(992101,"Shimmerweed Basket")
    verifyCategory("interact")
    selectObject(276,"Shimmerweed Basket")
    verifyCategory("quest")
    stout.objectives[1] = objective("item","6/6 Shimmerweed",6,6)
    journal({stout})
    verifyCategory("interact")
    journal(listed)
    verifyCategory("interact")
end)
check("Catching Wind credits formations only while data is needed",function()
    local entry = {questID=92840,title="Catching Wind",objectives={objective("monster","5/6 Gather Data on Elemental Currents",5,6)}}
    journal({entry})
    selectObject(697118,nil)
    verifyCategory("quest")
    selectObject(nil,"Windstone Formation")
    verifyCategory("quest")
    entry.objectives[1]=objective("monster","6/6 Gather Data on Elemental Currents",6,6)
    journal({entry})
    selectObject(697118,"Windstone Formation")
    verifyCategory("interact")
    journal(listed)
    verifyCategory("interact")
end)
check("a Fallen Log shows the quest icon on first approach without a hover or unit tooltip",function()
    journal({warmth(0)})
    local hover, calls = C_TooltipInfo.GetWorldCursor, 0
    C_TooltipInfo.GetWorldCursor = function() calls=calls+1 end
    selectObject(logID,"Fallen Log")
    verifyCategory("quest")
    assert(calls==0, "needed the world cursor to identify the log")
    C_TooltipInfo.GetWorldCursor = hover
    journal(listed)
end)
check("the log ID alone works with a collapsed quest and a localized objective",function()
    local entry = warmth(13)
    entry.objectives[1].text = "Bois de chauffage presque sec : 13/14"
    q.totalQuests, q.collapsed = 2, {[entry.questID]=entry}
    journal({whelps})
    selectObject(logID)
    verifyCategory("quest")
    q.totalQuests, q.collapsed = nil, nil
    journal(listed)
    verifyCategory("interact")
end)
check("only an exact Fallen Log caption can replace a missing template ID",function()
    journal({warmth(5)})
    selectObject(nil,nil,nil,"Fallen Log")
    verifyCategory("quest")
    selectObject(nil,"Fallen Log Pile")
    verifyCategory("interact")
    selectObject(286339,"Fallen Log") -- inventory item ID, not the world object
    verifyCategory("interact")
    journal(listed)
end)
check("a caption alone still permits other quest pickups when Finding Warmth is absent",function()
    local hover = C_TooltipInfo.GetWorldCursor
    C_TooltipInfo.GetWorldCursor = function()
        return {type=Enum.TooltipDataType.Object,lines={{type=0,leftText="Fallen Log"},
            {type=lt.QuestTitle,id=scripted.questID,leftText=scripted.title},
            {type=lt.QuestObjective,leftText="0/3 Quartermaster's Ledger",completed=false}}}
    end
    selectObject(nil,"Fallen Log")
    verifyCategory("quest")
    C_TooltipInfo.GetWorldCursor = hover
end)
check("a late Fallen Log name upgrades the hand without a mouseover or target change",function()
    journal({warmth(8)})
    local node = selectObject(nil)
    verifyCategory("interact")
    node.name = "Fallen Log"
    QA.fire("UNIT_NAME_UPDATE","nameplate1"); QA.advance(.2)
    verifyCategory("quest")
    journal(listed)
end)
check("an explicit second quest can still need the log after the firewood is collected",function()
    journal({warmth(14),scripted})
    local node = selectObject(logID,"Fallen Log")
    verifyCategory("interact")
    node.noTooltip = false
    node.lines = {{type=0,leftText="Fallen Log"},
        {type=lt.QuestTitle,id=scripted.questID,leftText=scripted.title},
        {type=lt.QuestObjective,leftText="0/3 Quartermaster's Ledger",completed=false}}
    QA.fire("PLAYER_SOFT_INTERACT_CHANGED"); QA.advance(.4)
    verifyCategory("quest")
    journal(listed)
end)
check("14/14 clears the marker on the same log even with stale quest hints",function()
    journal({warmth(13)})
    local node = selectObject(logID,"Fallen Log")
    verifyCategory("quest")
    node.noTooltip, node.related, node.cursor = false, true, "cursor_questinteract_32"
    node.lines = {{type=0,leftText="Fallen Log"},{type=lt.QuestTitle,id=99159,leftText="Finding Warmth"},
        {type=lt.QuestObjective,leftText="13/14 Mostly Dry Firewood",completed=false}}
    journal({warmth(14)},"QUEST_WATCH_UPDATE")
    verifyCategory("interact")
    journal({warmth(13)})
    verifyCategory("quest")
    node.lines[3].leftText="14/14 Mostly Dry Firewood"
    QA.fire("PLAYER_SOFT_INTERACT_CHANGED"); QA.advance(.4)
    verifyCategory("interact")
    journal(listed,"QUEST_REMOVED")
    verifyCategory("interact")
end)
check("the Fallen Log follows quest acceptance and removal and skips excluded quests",function()
    selectObject(logID,"Fallen Log")
    verifyCategory("interact")
    journal({warmth(3)},"QUEST_ACCEPTED")
    verifyCategory("quest")
    journal(listed,"QUEST_REMOVED")
    verifyCategory("interact")
    for _, flag in ipairs({"complete","failed","isHidden"}) do
        local entry = warmth(3)
        entry[flag] = true
        journal({entry})
        verifyCategory("interact")
    end
    journal(listed)
end)

for _, id in ipairs({626718, 626752}) do
    check("Dented Chest "..id.." shows treasure before the name or tooltip loads",function()
        selectObject(id)
        verifyCategory("treasure")
    end)
end
for _, id in ipairs({626718, 626752}) do
    for _, enabled in ipairs({true, false}) do
        check("late quest details for "..id.." with Treasure "..tostring(enabled), function()
            local entry = {questID=992045, title="Recover the Chest", objectives={
                objective("object","0/1 Dented Chest",0,1)}}
            journal({entry})
            NS.SetCategory("treasure", enabled)
            local node = selectObject(id)
            QA.advance(2)
            assert(ForeverGlimmerMarker:IsVisible() == enabled)
            if id == 626718 then
                node.name = "Dented Chest"
                QA.fire("UNIT_NAME_UPDATE", "nameplate1")
                QA.advance(.1)
            else
                node.noTooltip = false
                node.lines = {{type=0,leftText="Dented Chest"}}
                QA.advance(1.7)
            end
            verifyCategory("quest")
            NS.SetCategory("treasure", true)
            journal(listed)
            verifyCategory("treasure")
        end)
    end
end
check("only an exact Dented Chest caption identifies an unknown chest template",function()
    selectObject(nil,nil,"|cffffd100Dented Chest|r")
    verifyCategory("treasure")
    selectObject(nil,nil,"Dented Chest Key")
    verifyCategory("interact")
end)
check("a required Dented Chest takes quest priority until its objective clears",function()
    local entry = {questID=992045, title="Recover the Chest", objectives={
        objective("object","0/1 Dented Chest",0,1)}}
    selectObject(626752,"Dented Chest")
    journal({felix,whelps,scripted,entry})
    verifyCategory("quest")
    journal(listed)
    verifyCategory("treasure")
end)

for i, name in ipairs(names) do
    check(name.." shows the gold icon even when only its template ID is available",function()
        selectObject(ids[i],nil,nil,nil)
        verifyCategory("quest")
    end)
end
check("exact localized objective names resolve a previously unknown object ID",function()
    local entry = {questID=992034, title="Les archives", objectives={
        objective("item","0/1 Registre de l’intendant",0,1),
        objective("object","Levier des archives: 0/1",0,1)}}
    journal({felix,scripted,entry})
    selectObject(992101,"Registre de l’intendant")
    verifyCategory("quest")
    selectObject(992102,nil,"Levier des archives")
    verifyCategory("quest")
    journal(listed)
    verifyCategory("interact")
end)
check("counter suffix and curly apostrophe match an exact bound nameplate",function()
    selectObject(992103,nil,nil,"Quartermaster’s Ledger")
    verifyCategory("quest")
end)
check("generic soft-target tooltip keeps the specific caption on its nameplate",function()
    local getUnit = C_TooltipInfo.GetUnit
    C_TooltipInfo.GetUnit = function(unit)
        if unit == "softinteract" then return {lines={{type=0,leftText="Interact"}}} end
        return getUnit(unit)
    end
    selectObject(992106,nil,"Quartermaster's Ledger")
    verifyCategory("quest")
    C_TooltipInfo.GetUnit = getUnit
end)
check("only our own QuestPlayer objective rows count for a bound container",function()
    local node = selectObject(992107,"Lacquered Footlocker")
    node.noTooltip, node.related = false, true
    node.cursor = "cursor_questinteract_32"
    local player = {type=lt.QuestPlayer, leftText="Ilya-Ravencrest"}
    node.lines = {{type=0,leftText="Lacquered Footlocker"},
        {type=lt.QuestTitle,id=scripted.questID,leftText=scripted.title},player,
        {type=lt.QuestObjective,leftText="0/3 Quartermaster's Ledger",completed=false}}
    QA.fire("PLAYER_SOFT_INTERACT_CHANGED"); QA.advance(.4)
    verifyCategory("interact")
    player.leftText="Ilya-Ironforge"
    QA.fire("PLAYER_SOFT_INTERACT_CHANGED"); QA.advance(.4)
    verifyCategory("quest")
end)
check("arbitrary quest text, names with extra words and an ordinary box keep the hand",function()
    for _,name in ipairs({"Ledger", "Quartermaster's Ledger Stand", "Box", "A Refugee's Quandary",
        "Frostmane Troll Whelp slain"}) do
        selectObject(992104,name)
        verifyCategory("interact")
    end
end)
check("a different object under the mouse cannot turn this plain object into a pickup",function()
    local hover = C_TooltipInfo.GetWorldCursor
    C_TooltipInfo.GetWorldCursor = function()
        return {type=Enum.TooltipDataType.Object, lines={{type=0,leftText=names[1]},
            {type=lt.QuestTitle,id=3361,leftText=felix.title},
            {type=lt.QuestObjective,leftText="0/1 "..names[1],completed=false}}}
    end
    selectObject(992105,"Training Supplies")
    verifyCategory("interact")
    C_TooltipInfo.GetWorldCursor = hover
end)
check("verified hovering over the same object can supply its only readable caption",function()
    local oldSame, oldHover = UnitIsUnit, C_TooltipInfo.GetWorldCursor
    UnitIsUnit = function(a,b)
        if a == "mouseover" and b == "softinteract" then return true end
        return oldSame(a,b)
    end
    C_TooltipInfo.GetWorldCursor = function()
        return {type=Enum.TooltipDataType.Object,lines={{type=0,leftText="Quartermaster's Ledger"}}}
    end
    selectObject(nil,nil)
    verifyCategory("quest")
    UnitIsUnit, C_TooltipInfo.GetWorldCursor = oldSame, oldHover
end)
check("matching object captions allow a bound native quest row for a differently named container",function()
    local old = C_TooltipInfo.GetWorldCursor
    C_TooltipInfo.GetWorldCursor = function()
        return {type=Enum.TooltipDataType.Object,lines={{type=0,leftText="Weathered Strongbox"},
            {type=lt.QuestTitle,id=scripted.questID,leftText=scripted.title},
            {type=lt.QuestObjective,leftText="0/3 Quartermaster's Ledger",completed=false}}}
    end
    selectObject(992800,"Weathered Strongbox")
    verifyCategory("quest")
    selectObject(nil,nil)
    verifyCategory("interact")
    C_TooltipInfo.GetWorldCursor = old
end)
check("full GUID confirms the hover but a different GUID vetoes matching captions",function()
    local oldHover = C_TooltipInfo.GetWorldCursor
    local guid = "GameObject-0-1-99-123-992801-01"
    C_TooltipInfo.GetWorldCursor = function()
        return {type=Enum.TooltipDataType.Object,guid=guid,lines={{type=0,leftText="Ancient Footlocker"},
            {type=lt.QuestTitle,id=scripted.questID,leftText=scripted.title},
            {type=lt.QuestObjective,leftText="0/3 Quartermaster's Ledger",completed=false}}}
    end
    selectObject(992801,nil)
    verifyCategory("quest")
    guid="GameObject-0-1-99-123-992801-02"
    selectObject(992801,"Ancient Footlocker")
    verifyCategory("interact")
    C_TooltipInfo.GetWorldCursor = oldHover
end)
check("the three language-independent Felix IDs resolve the individual journal slots",function()
    local namesInJournal = {"Boîte de Félix","Coffre de Félix","Seau de boulons de Félix"}
    for i=1,3 do felix.objectives[i].text="0/1 "..namesInJournal[i] end
    felix.objectives[2].finished=true
    journal(listed)
    for i=1,3 do
        selectObject(ids[i],nil)
        verifyCategory(i==2 and "interact" or "quest")
    end
    for i=1,3 do felix.objectives[i].text="0/1 "..names[i] end
    felix.objectives[2].finished=false
    journal(listed)
end)
check("a collapsed entry and a later quest data load both recognise the selected box",function()
    q.totalQuests, q.collapsed = 2, {[felix.questID]=felix}
    journal({whelps})
    selectObject(ids[1],nil)
    verifyCategory("quest")
    q.totalQuests, q.collapsed = nil, nil
    local objectives = felix.objectives
    felix.objectives=nil
    journal(listed)
    verifyCategory("interact")
    felix.objectives=objectives
    QA.fire("QUEST_DATA_LOAD_RESULT",felix.questID,true); QA.advance(.3)
    verifyCategory("quest")
end)
check("ordinary container labels and the quest's inventory item IDs do not identify a ground pickup",function()
    local generic = {questID=992042,title="Boxes",objectives={objective("item","0/1 Box",0,1)}}
    journal({felix,scripted,generic})
    selectObject(nil,"Box")
    verifyCategory("interact")
    for _,itemID in ipairs({10438,16313,16314}) do
        selectObject(itemID,nil)
        verifyCategory("interact")
    end
    journal(listed)
end)
check("one completed Felix objective does not affect the other two",function()
    selectObject(ids[1],names[1])
    felix.objectives[1].numFulfilled = 1
    journal(listed,"QUEST_WATCH_UPDATE")
    verifyCategory("interact")
    for i = 2, 3 do selectObject(ids[i], names[i]); verifyCategory("quest") end
    felix.objectives[1].numFulfilled = 0
    journal(listed)
end)
check("known collected box stays unmarked with stale native quest signals",function()
    local node = selectObject(ids[1], names[1])
    felix.objectives[1].finished = true
    node.noTooltip, node.related, node.cursor = false, true, "cursor_questinteract_32"
    node.lines = {{type=0,leftText=names[1]},{type=lt.QuestTitle,id=3361,leftText=felix.title},
        {type=lt.QuestObjective,leftText="0/1 "..names[1],completed=false}}
    journal(listed)
    verifyCategory("interact")
    felix.objectives[1].finished = false
    journal(listed)
    verifyCategory("quest")
end)
check("removing or failing a quest clears its gold icon without selecting the object again",function()
    selectObject(ids[2], names[2])
    journal({whelps,scripted},"QUEST_REMOVED"); verifyCategory("interact")
    journal(listed,"QUEST_ACCEPTED"); verifyCategory("quest")
    felix.failed=true; journal(listed); verifyCategory("interact")
    felix.failed=false; journal(listed); verifyCategory("quest")
    felix.complete=true; journal(listed); verifyCategory("interact")
    felix.complete=false; journal(listed); verifyCategory("quest")
end)
check("release fixture supports simultaneous whelps and the generic-cursor pickup",function()
    for i = 2, 3 do
        local unit="nameplate"..i
        q.add(unit,706,"Frostmane Troll Whelp",{
            {type=lt.QuestTitle,id=whelps.questID,leftText=whelps.title},
            {type=lt.QuestObjective,leftText=whelps.objectives[1].text,completed=false}})
        QA.fire("NAME_PLATE_UNIT_ADDED",unit)
        assert(NS.IsQuestKillUnit(unit))
    end
    selectObject(ids[1],names[1])
    verifyCategory("quest")
    local markers=0
    for _,frame in ipairs(QA.frames) do
        if frame:IsVisible() and type(frame.name)=="string" and frame.name:match("^ForeverGlimmerQuestKillMarker") then
            assert(frame.children[1]:GetTexture()==NS.IconPath("quest"))
            markers=markers+1
        end
    end
    assert(markers==2, "expected one visible gold marker per live whelp")
end)
check("repeated queries for a pickup do not rescan the journal",function()
    local scans=q.scans
    for _=1,20 do assert(NS.Detect()=="quest") end
    assert(q.scans==scans)
end)
check("a treasure follows an unfinished pickup objective without waiting for mouseover",function()
    journal(listed)
    selectObject(74447,"Large Iron Bound Chest")
    verifyCategory("treasure")
    local pickup = {questID=999999, title="Test pickup", objectives={
        objective("item","0/1 Large Iron Bound Chest",0,1)}}
    journal({pickup},"QUEST_ACCEPTED")
    verifyCategory("quest")
    pickup.objectives[1] = objective("item","1/1 Large Iron Bound Chest",1,1)
    journal({pickup})
    verifyCategory("treasure")
    journal(listed)
end)
check("the plate label or a late tooltip can identify a chest with no GUID",function()
    selectObject(nil,nil,nil,"Large Solid Chest")
    verifyCategory("treasure")
    local node = selectObject(nil)
    verifyCategory("interact")
    node.lines = {{type=0,leftText="Dented Footlocker"}}
    node.noTooltip = false
    QA.advance(.6)
    verifyCategory("treasure")
    NS.SetCategory("treasure",false)
    QA.advance(.5)
    assert(not ForeverGlimmerMarker:IsVisible())
    NS.SetCategory("treasure",true)
    QA.advance(.5)
    verifyCategory("treasure")
end)
check("two different containers for the same item work without hovering",function()
    local quest={questID=17,title="Supplies",objectives={objective("item","0/12 Supplies",0,12)}}
    journal({quest})
    selectObject(126049,nil)
    verifyCategory("quest")
    selectObject(128293,nil)
    verifyCategory("quest")
    quest.objectives[1]=objective("item","12/12 Supplies",12,12)
    journal({quest})
    assert(NS.Detect()~="quest")
    quest.objectives[1]=objective("item","0/4 Supplies",0,4)
    journal({quest})
    assert(NS.Detect()~="quest")
    journal({})
    assert(NS.Detect()~="quest")
end)
check("a shared object remains marked for another unfinished quest",function()
    local first={questID=28,title="First",objectives={objective("object","1/1 First",1,1)}}
    local second={questID=29,title="Second",objectives={objective("object","0/1 Second",0,1)}}
    journal({first,second})
    selectObject(15885,nil)
    verifyCategory("quest")
    journal({first})
    assert(NS.Detect()~="quest")
end)
check("collapsed journal retains imported objects without a tooltip",function()
    local tested=0
    q.setJournal({{isHeader=true}})
    q.totalQuests=1
    for id,slots in pairs(NS.QuestSources) do
        if not NS.PickupSources[id] then
            local goals={}
            for index,slot in pairs(slots) do
                for j=1,index-1 do goals[j]=goals[j] or objective("monster","Other",0,1) end
                goals[index]=objective(slot[1],"Example",0,math.max(1,slot[2]))
            end
            q.collapsed={[id]={questID=id,objectives=goals}}
            NS.RefreshQuestKills()
            for _,slot in pairs(slots) do
                for j=3,#slot do assert(NS.MatchQuestObject(slot[j],{}),id.."/"..slot[j]) end
            end
            tested=tested+1
        end
    end
    assert(tested==326)
    q.totalQuests,q.collapsed=nil,nil
    journal(listed)
end)
check("complete catalogue resolves by ID and clears each finished objective",function()
    local quests,links,unique,seen=0,0,0,{}
    for id,slots in pairs(NS.QuestSources) do
        quests=quests+1
        for index,slot in pairs(slots) do
            local goals={}
            for j=1,index-1 do goals[j]=objective("monster","Other",0,1) end
            local total=math.max(1,slot[2])
            for _,have in ipairs({0,total}) do
                goals[index]=objective(slot[1],"Example",have,total)
                NS.ResetQuestObjects()
                NS.CacheQuestObjects({questID=id},goals)
                for j=3,#slot do
                    local object=slot[j]
                    assert(NS.MatchQuestObject(object,{})==(have==0),id.."/"..object)
                    if have==0 then
                        links=links+1
                        if not seen[object] then unique=unique+1;seen[object]=true end
                    end
                end
            end
        end
    end
    assert(quests==329 and links==512 and unique==443)
end)
return count
