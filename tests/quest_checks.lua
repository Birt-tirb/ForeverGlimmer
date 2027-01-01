local q, lineType = QA.quest, Enum.TooltipDataLineType
local count = 0
local function check(name, body)
    local ok, err = pcall(body)
    assert(ok, "quest kills ["..name.."] "..tostring(err))
    count = count + 1
end
local function objective(kind, description, have, need, finished)
    return {type=kind, text=description, numFulfilled=have, numRequired=need, finished=finished == true}
end
local wolf = objective("monster", "Ragged Young Wolf slain: 1/5", 1, 5)
local stag = objective("monster", "Snow Stag slain: 2/2", 2, 2, true)
local pelt = objective("item", "Wolf Pelt: 1/4", 1, 4)
local winter = {questID=104, title="Into the Snow", objectives={wolf,stag,pelt}}
local bandit = objective("monster", "Frostmane brigands slain: 0/6", 0, 6)
local camp = {questID=117,title="Break the Camp",objectives={bandit}}
local function lines(entry, text, whole)
    return {{type=lineType.QuestTitle,id=entry.questID,leftText=entry.title},
        {type=lineType.QuestObjective,leftText=text,completed=whole == true}}
end
local function add(index,id,name,entry,text)
    local unit="nameplate"..index
    local node=q.add(unit,id,name,lines(entry,text))
    QA.fire("NAME_PLATE_UNIT_ADDED",unit)
    return node
end
local function match(u) return not not NS.IsQuestKillUnit(u) end
local function anchorOn(marker,plate)
    local anchor = select(2,marker:GetPoint())
    while type(anchor)=="table" do
        if anchor==plate then return true end
        anchor=anchor:GetParent()
    end
end
local function markerFor(node)
    local found
    for _,frame in ipairs(QA.frames) do
        if frame:IsVisible() and type(frame.name)=="string" and frame.name:match("^ForeverGlimmerQuestKillMarker")
            and anchorOn(frame,node.plate) then
            assert(not found, "more than one marker on the same nameplate")
            assert(frame:GetParent()==UIParent, "unexpected marker parent")
            assert(frame.children[1] and frame.children[1]:GetTexture()==NS.IconPath("quest"), "unexpected marker texture")
            found=frame
        end
    end
    return found
end
local function refresh() QA.fire("QUEST_LOG_UPDATE"); QA.advance(1.2) end
q.setJournal({{title="Dun Morogh",isHeader=true},winter,camp})
local first=q.add("nameplate1",1003,"Ragged Young Wolf",lines(winter,wolf.text))
local second=q.add("nameplate2",1003,"Ragged Young Wolf",lines(winter,wolf.text))
QA.fire("ADDON_LOADED","ForeverGlimmer"); QA.fire("PLAYER_LOGIN")
QA.fire("PLAYER_ENTERING_WORLD"); QA.advance(1.2)
check("two visible spawns of an unfinished kill objective on login",function()
    assert(match("nameplate1") and match("nameplate2"))
    assert(markerFor(first) and markerFor(second))
    assert(not UnitExists("target") and not UnitExists("softinteract"))
end)
local troll=add(3,5432,"Frostmane Ambusher",camp,bandit.text)
local notNeeded=add(4,4321,"Snow Stag",winter,stag.text)
local drop=add(6,7654,"Pelt Scavenger",winter,pelt.text)
local journalAbsent={questID=892,title="Their Own Quest"}
local party=add(7,7543,"Other Brigand",journalAbsent,bandit.text)
QA.advance(1.2)
check("grouped mob objectives and an untracked quest yield a separate icon",function()
    assert(match("nameplate3") and markerFor(troll))
    assert(markerFor(first) and markerFor(second))
end)
check("a mixed quest marks the item source but skips completed siblings and party-only quests",function()
    assert(not match("nameplate4") and not markerFor(notNeeded))
    assert(match("nameplate6") and markerFor(drop))
    assert(not match("nameplate7") and not markerFor(party))
end)
check("alive, attackable NPCs only",function()
    for _,flags in ipairs({{"dead",true,false},{"player",true,false},{"attackable",false,true}}) do
        first[flags[1]]=flags[2]; assert(not match("nameplate1"), flags[1])
        first[flags[1]]=flags[3]
    end
end)
check("an untyped relationship from an NPC questgiver has no kill marker",function()
    local contact=add(8,319,"Captain Bramble",winter,"A chat with Captain Bramble")
    contact.lines={{type=lineType.QuestTitle,id=winter.questID,leftText=winter.title}}
    QA.advance(1.2); assert(not match("nameplate8") and not markerFor(contact))
end)
check("simultaneous quest object and kill NPCs use the identical gold texture",function()
    local lever=q.add("nameplate9",9284,"Sealed Ledger",{})
    lever.attackable=false; lever.object=true; lever.guid="GameObject-0-1-99-123-9284-09"
    q.interact=lever
    QA.fire("PLAYER_SOFT_INTERACT_CHANGED"); QA.fire("NAME_PLATE_UNIT_ADDED","nameplate9"); QA.advance(1.2)
    assert(ForeverGlimmerMarker:IsVisible() and anchorOn(ForeverGlimmerMarker,lever.plate))
    assert(ForeverGlimmerMarker.children[1]:GetTexture()==NS.IconPath("quest"))
    assert(not markerFor(lever))
    assert(markerFor(first) and markerFor(second) and markerFor(troll))
    q.interact=nil; q.remove("nameplate9"); QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
end)
check("global and per-quest settings apply to each visible mob immediately",function()
    NS.SetCategorySize("quest",71); NS.SetOpacity(65); NS.SetIconHeight("quest",20)
    for _,node in ipairs({first,second,troll}) do
        local marker=assert(markerFor(node))
        assert(marker:GetWidth()==71 and marker:GetHeight()==71 and marker:GetAlpha()==.65)
        local from,_,to,_,offset=marker:GetPoint()
        assert(from=="BOTTOM" and to=="TOP" and offset>=20, "height or clearance missing")
    end
    NS.SetCategory("quest",false); assert(not markerFor(first) and not markerFor(troll))
    NS.SetCategory("quest",true); QA.advance(.4); assert(markerFor(first) and markerFor(troll))
    NS.SetEnabled(false); assert(not markerFor(first) and not markerFor(troll))
    NS.SetEnabled(true); QA.advance(.4); assert(markerFor(first) and markerFor(troll))
end)
check("plate matching uses a cached quest log",function()
    local scans=q.scans
    for i=1,30 do assert(match("nameplate3")); assert(match("nameplate6")) end
    assert(q.scans==scans,"journal scanned for each NPC")
end)
check("player and party progress on the same quest are kept distinct",function()
    for _,label in ipairs({"Ilya-Ironforge","Ilya-Ravencrest","Torin"}) do
        first.lines={lines(winter,wolf.text)[1],{type=lineType.QuestPlayer,leftText=label},
            lines(winter,wolf.text)[2]}
        assert(match("nameplate1")==(label=="Ilya-Ironforge"),label)
    end
    first.lines=lines(winter,wolf.text)
end)
check("inexact names require a kill row from the correct journal quest",function()
    troll.lines={{type=lineType.QuestTitle,leftText=camp.title},
        {type=lineType.QuestObjective,leftText="0/6 |cffffffffFrostmane brigands slain|r"}}
    assert(match("nameplate3"))
    troll.lines[1].id=journalAbsent.questID; assert(not match("nameplate3"))
    troll.lines=lines(camp,bandit.text,true); assert(not match("nameplate3"))
    troll.lines=lines(camp,bandit.text)
end)
check("explicit-name fallback requires a player quest relation outdoors",function()
    local old=first.lines
    first.lines={}
    assert(match("nameplate1"))
    first.related=false; assert(not match("nameplate1")); first.related=true
    q.inInstance=true; assert(not match("nameplate1")); q.inInstance=nil
    first.name="Ragged Young Wolf Pup"; assert(not match("nameplate1"))
    first.name="Ragged Young Wolf"; first.lines=old
end)
check("collapsed journal headers use live membership before accepting tooltip quests",function()
    q.setJournal({{title="Dun Morogh",isHeader=true}}); q.totalQuests=1
    q.collapsed={[camp.questID]=camp}
    refresh(); assert(markerFor(troll)); assert(not markerFor(first) and not markerFor(party))
    q.collapsed=nil; q.totalQuests=nil; q.setJournal({winter,camp}); refresh()
end)
check("delayed objective data can add a marker without reacquiring its nameplate",function()
    local requests=0
    C_QuestLog.RequestLoadQuestByID=function(id)
        assert(id==camp.questID)
        requests=requests+1
    end
    local saved=camp.objectives
    camp.objectives=nil; refresh(); assert(not markerFor(troll) and markerFor(first))
    assert(requests==1)
    QA.fire("QUEST_DATA_LOAD_RESULT",camp.questID,false); QA.advance(.3)
    refresh(); assert(requests==1 and not markerFor(troll))
    local scans=q.scans
    QA.fire("QUEST_DATA_LOAD_RESULT",8637,true); QA.advance(.2); assert(q.scans==scans)
    camp.objectives=saved; QA.fire("QUEST_DATA_LOAD_RESULT",camp.questID,true); QA.advance(.6)
    assert(markerFor(troll) and requests==1)
    C_QuestLog.RequestLoadQuestByID=nil
end)
check("failed load retries with backoff, recovers and stops when abandoned",function()
    local saved, requests=camp.objectives,0
    C_QuestLog.RequestLoadQuestByID=function(id)
        if id==camp.questID then requests=requests+1 end
    end
    camp.objectives=nil; refresh()
    QA.fire("QUEST_DATA_LOAD_RESULT",camp.questID,false)
    QA.advance(2.2); assert(requests==2,"missing retry")
    camp.objectives=saved; QA.fire("QUEST_DATA_LOAD_RESULT",camp.questID,true)
    QA.advance(6); assert(markerFor(troll) and requests==2)
    camp.objectives=nil; refresh(); QA.advance(15); assert(requests==5,"unbounded retries")
    q.setJournal({winter}); refresh()
    q.setJournal({winter,camp}); refresh(); assert(requests==6)
    q.setJournal({winter}); refresh(); QA.advance(8); assert(requests==6)
    C_QuestLog.RequestLoadQuestByID=nil
    camp.objectives=saved; q.setJournal({winter,camp}); refresh()
end)
check("failed, finished and abandoned quests never donate stale kill credit",function()
    for _,state in ipairs({"failed","complete"}) do
        winter[state]=true; refresh()
        assert(not markerFor(first) and markerFor(troll),state)
        winter[state]=nil
    end
    refresh()
end)
check("journal progress counts and scripted actions don't misclassify NPCs",function()
    local entry={questID=588,title="Steady Work",objectives={
        objective("monster","Shy horses soothed: 0/5",0,5),
        objective("monster","Snow Stag slain: 4/4",4,4),
        objective("object","Frostmane supplies recovered: 0/3",0,3),
    }}
    q.setJournal({winter,camp,entry})
    local previous=notNeeded.lines
    for _,row in ipairs(entry.objectives) do
        notNeeded.lines=lines(entry,row.text)
        refresh(); assert(not markerFor(notNeeded),row.text)
    end
    notNeeded.lines=previous; q.setJournal({winter,camp}); refresh()
end)
check("a typed shared monster objective can match different species on their own tooltip",function()
    local thinned=objective(nil,"Wolf pack thinned: 0/6",0,6)
    thinned.objectiveType=0
    local entry={questID=782,title="Thin the Pack",objectives={thinned}}
    q.setJournal({entry})
    local oldFirst,oldSecond=first.lines,second.lines
    first.lines=lines(entry,thinned.text); second.lines=lines(entry,thinned.text)
    second.name="Frost Wolf"; refresh()
    assert(markerFor(first) and markerFor(second) and not markerFor(troll))
    thinned.type="item"; refresh(); assert(not markerFor(first) and not markerFor(second))
    first.lines,second.lines=oldFirst,oldSecond
    second.name="Ragged Young Wolf"; q.setJournal({winter,camp}); refresh()
end)
check("completed objective clears the whole pack while another remains",function()
    wolf.finished=true; wolf.numFulfilled=5
    refresh(); assert(not markerFor(first) and not markerFor(second))
    assert(markerFor(troll))
    wolf.finished=false; wolf.numFulfilled=1; refresh()
end)
check("item-only quest marks multiple species using their own objective tooltips",function()
    local feather=objective("item","Snow Feather: 0/4",0,4)
    local beak=objective(nil,"Bent Beak: 0/1",0,1)
    beak.objectiveType=Enum.QuestObjectiveType and Enum.QuestObjectiveType.Item or 1
    local entry={questID=7821,title="Winter Feathers",objectives={feather,beak}}
    q.setJournal({entry})
    first.lines=lines(entry,"0/4 |cffffffff|Hitem:9123::::::::|h[Snow Feather]|h|r")
    second.lines=lines(entry,feather.text)
    troll.lines=lines(entry,beak.text)
    refresh()
    assert(markerFor(first) and markerFor(second) and markerFor(troll))
    assert(not markerFor(drop) and not markerFor(notNeeded), "unrelated mobs on other quests")

    local original=first.lines
    for _,unrelated in ipairs({{original[1]},lines(entry,feather.text,true),
        lines(entry,"Snow Feather Pouch: 0/4"),lines(journalAbsent,feather.text)}) do
        first.lines=unrelated
        assert(not match("nameplate1"),"a related quest alone or a stale objective is insufficient")
    end
    first.lines=original
    first.noTooltip=true
    local previousName=first.name
    first.name="Snow Feather"
    assert(not match("nameplate1"),"item name and generic quest relation alone are insufficient")
    first.name=previousName; first.noTooltip=nil
    for _,field in ipairs({"player","playerControlled","dead"}) do
        first[field]=true; assert(not match("nameplate1"),field); first[field]=nil
    end
    first.attackable=false; assert(not match("nameplate1")); first.attackable=true

    second.lines={lines(entry,feather.text)[1], {type=lineType.QuestPlayer,leftText="Torin"},
        lines(entry,feather.text)[2]}
    refresh(); assert(markerFor(first) and not markerFor(second) and markerFor(troll))
    second.lines=lines(entry,feather.text)
    feather.numFulfilled=4 -- The journal has updated but the two NPC tooltip counts are stale.
    refresh(); assert(not markerFor(first) and not markerFor(second) and markerFor(troll))
    q.setJournal({}); refresh(); assert(not markerFor(troll))
    first.lines=lines(winter,wolf.text); second.lines=lines(winter,wolf.text); troll.lines=lines(camp,bandit.text)
    q.setJournal({winter,camp}); refresh()
end)
check("kill credit from a second independent quest keeps the same NPC marked",function()
    local extra={questID=142,title="A Second Order",objectives={objective("monster","Wolves slain: 0/4",0,4)}}
    local more=lines(extra,extra.objectives[1].text)
    first.lines=lines(winter,wolf.text)
    for _,line in ipairs(more) do table.insert(first.lines,line) end
    wolf.finished=true; q.setJournal({winter,camp,extra})
    refresh(); assert(markerFor(first) and not markerFor(second))
    q.setJournal({winter,camp}); refresh(); assert(not markerFor(first))
    wolf.finished=false; first.lines=lines(winter,wolf.text); refresh()
end)
check("Bugged marks both Valanaar Skyhopper candidates without tooltip until 8/8",function()
    local goal=objective("monster","Enchanted Skyhopper slain: 7/8",7,8)
    local bug={questID=93949,title="Bugged",objectives={goal}}
    local hopper=q.add("nameplate31",251727,"Skyhopper",{})
    local other=q.add("nameplate32",251314,"Skyhopper",{})
    hopper.noTooltip=true; other.noTooltip=true
    hopper.related=false; other.related=false
    q.setJournal({bug,camp}); refresh()
    QA.fire("NAME_PLATE_UNIT_ADDED","nameplate31"); QA.fire("NAME_PLATE_UNIT_ADDED","nameplate32")
    assert(markerFor(hopper) and markerFor(other) and markerFor(troll))
    q.totalQuests,q.collapsed=2,{[93949]=bug}
    q.setJournal({camp}); refresh()
    assert(markerFor(hopper) and markerFor(other),"collapsed Bugged")
    q.totalQuests,q.collapsed=nil,nil
    q.setJournal({bug,camp}); refresh()
    hopper.noTooltip=false; hopper.lines=lines(bug,"8/8 Enchanted Skyhopper slain")
    assert(not match("nameplate31"))
    other.dead=true; assert(not match("nameplate32")); other.dead=false
    hopper.noTooltip=true
    goal.numFulfilled=8; refresh()
    assert(not markerFor(hopper) and not markerFor(other))
    goal.numFulfilled=0; q.setJournal({winter,camp}); refresh()
    assert(not match("nameplate31") and not match("nameplate32"))
    QA.fire("NAME_PLATE_UNIT_REMOVED","nameplate31"); QA.fire("NAME_PLATE_UNIT_REMOVED","nameplate32")
end)
check("Feathers for Binding identifies only the confirmed Shriekling when its tooltip is empty",function()
    local feathers=objective("item","Pristine Shriekling Feather: 19/20",19,20)
    local feathersQuest={questID=94486,title="Feathers for Binding",objectives={feathers}}
    local bird=q.add("nameplate11",256092,"Shadowgale Shriekling",{})
    local lookalike=q.add("nameplate12",256093,"Shadowgale Shriekling",{})
    bird.noTooltip=true; lookalike.noTooltip=true
    bird.related=false; lookalike.related=false
    q.setJournal({feathersQuest,camp}); refresh()
    QA.fire("NAME_PLATE_UNIT_ADDED","nameplate11"); QA.fire("NAME_PLATE_UNIT_ADDED","nameplate12")
    assert(markerFor(bird) and not markerFor(lookalike) and markerFor(troll))

    bird.noTooltip=nil; bird.lines=lines(feathersQuest,"20/20 Pristine Shriekling Feather")
    assert(not match("nameplate11"),"my newer completed tooltip wins over cached 19/20 count")
    table.insert(bird.lines,2,{type=lineType.QuestPlayer,leftText="Torin"})
    assert(match("nameplate11"),"another player's finished count cannot cancel my 19/20 objective")
    bird.noTooltip=true
    bird.attackable=false; assert(not match("nameplate11")); bird.attackable=true
    bird.dead=true; assert(not match("nameplate11")); bird.dead=nil
    local savedGUID=bird.guid
    bird.guid="Player-0-256092"; assert(not match("nameplate11"))
    bird.guid="GameObject-0-1-99-123-256092-011"; assert(not match("nameplate11"))
    bird.guid=savedGUID
    feathers.numFulfilled=20; refresh()
    assert(not markerFor(bird) and markerFor(troll),"collecting the last feather must clear only this objective")
    feathers.numFulfilled=19; feathers.text="Plume de stridulon immaculée : 19/20"
    q.setJournal({{title="Zone",isHeader=true},camp}); q.totalQuests=2; q.collapsed={[94486]=feathersQuest}
    refresh(); assert(markerFor(bird) and not markerFor(lookalike),"collapsed, untracked, localized quest")
    q.totalQuests=nil; q.collapsed=nil; q.setJournal({winter,camp}); refresh()
    assert(not markerFor(bird) and markerFor(troll),"abandoned quest")
    q.remove("nameplate11"); q.remove("nameplate12")
end)
check("partly restricted feather tooltips preserve proven sources and require fresh objective attribution",function()
    local secret={_mockSecret=true}
    local feathers=objective("item","Pristine Shriekling Feather: 19/20",19,20)
    local entry={questID=94486,title="Feathers for Binding",objectives={feathers}}
    local bird=q.add("nameplate11",256092,"Shadowgale Shriekling",{})
    local other=q.add("nameplate12",12345,"Unconfirmed bird",{})
    q.setJournal({entry}); refresh()
    local title, incomplete=unpack(lines(entry,"19/20 Pristine Shriekling Feather"))
    local complete={type=lineType.QuestObjective,leftText="20/20 Pristine Shriekling Feather"}
    for _,redacted in ipairs({secret,{type=secret}}) do
        bird.lines={title,redacted,complete}
        other.lines={title,redacted,incomplete}
        assert(match("nameplate11"),"unattributed row vetoed the independently confirmed bird")
        assert(not match("nameplate12"),"unattributed row marked an unconfirmed bird")
        bird.lines={title,redacted,title,complete}
        assert(not match("nameplate11"),"fresh trustworthy completion must veto cached 19/20")
        other.lines={title,redacted,title,incomplete}
        assert(match("nameplate12"),"fresh trustworthy incomplete row must restore attribution")
    end
    for _,field in ipairs({"completed","numFulfilled","numRequired"}) do
        local row={type=lineType.QuestObjective,leftText="Pristine Shriekling Feather"}
        row[field]=secret
        bird.lines={title,row}; other.lines={title,row}
        assert(match("nameplate11") and not match("nameplate12"),field)
    end
    q.remove("nameplate11"); q.remove("nameplate12")
    q.setJournal({winter,camp}); refresh()
end)
check("abandon/turn-in removes markers from already visible nameplates",function()
    q.setJournal({camp}); refresh()
    assert(not markerFor(first) and not markerFor(second) and markerFor(troll))
    q.setJournal({winter,camp}); refresh(); assert(markerFor(first))
end)
check("a corpse stops displaying its kill icon despite a stale tooltip",function()
    first.dead=true; QA.fire("UNIT_HEALTH","nameplate1"); QA.advance(.5)
    assert(not markerFor(first) and markerFor(second) and markerFor(troll))
end)
check("reused nameplate token cannot inherit an earlier spawn's quest icon",function()
    local plate=second.plate
    q.remove("nameplate2")
    local unrelated=q.add("nameplate2",1012,"Wild Hare",{},plate)
    QA.fire("NAME_PLATE_UNIT_ADDED","nameplate2"); QA.advance(1)
    assert(not markerFor(unrelated) and markerFor(troll))
    q.remove("nameplate2")
    second=q.add("nameplate2",1003,"Ragged Young Wolf",lines(winter,wolf.text),plate)
    QA.fire("NAME_PLATE_UNIT_ADDED","nameplate2"); QA.advance(.5)
    assert(markerFor(second))
end)
check("combat and restricted units leave other readable NPCs working",function()
    QA.setCombat(true); QA.fire("PLAYER_REGEN_DISABLED")
    local writes=QA.blockedWrites
    local opaque=q.add("nameplate10",1876,"Opaque creature",{})
    opaque.plate.forbidden=true
    QA.fire("NAME_PLATE_UNIT_ADDED","nameplate10"); QA.advance(.6)
    assert(not markerFor(opaque) and markerFor(troll) and QA.blockedWrites==writes)
    second.dead=true; QA.fire("UNIT_HEALTH","nameplate2"); QA.advance(.5); assert(not markerFor(second))
    QA.setCombat(false); QA.fire("PLAYER_REGEN_ENABLED"); QA.advance(.5); assert(markerFor(troll))
end)
check("world transitions release markers and seed already-visible units on return",function()
    QA.fire("PLAYER_LEAVING_WORLD"); QA.advance(.3); assert(not markerFor(troll))
    QA.fire("PLAYER_ENTERING_WORLD"); QA.advance(1.2); assert(markerFor(troll))
    QA.fire("PLAYER_LOGOUT"); QA.advance(.3); assert(not markerFor(troll))
end)
return count
