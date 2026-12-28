local passed=0
local function check(name,f)
    local ok,err=pcall(f)
    if not ok then error("FAILED ["..name.."]: "..tostring(err)) end
    passed=passed+1
end
local function eq(actual,expected)
    assert(actual==expected,("wanted %s, got %s"):format(tostring(expected),tostring(actual)))
end
local function newTarget(opts)
    local plate=QA.target(opts)
    QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
    QA.advance(.4)
    return plate
end
local function region(root,predicate)
    if predicate(root) then return root end
    for _,c in ipairs(root.children) do
        local hit=region(c,predicate)
        if hit then return hit end
    end
end
local function visibleArt(marker,category)
    return region(marker,function(r)
        return r:IsVisible() and type(r.texture)=="string" and
            r.texture:lower():match("art[/\\]"..category.."%.?t?g?a?$")
    end)
end
local function hasAnchor(marker,plate)
    local parent=marker
    while parent do
        if parent==plate then return true end
        parent=parent:GetParent()
    end
    for _,p in ipairs(marker.points) do
        local anchor=p[2]
        while type(anchor)=="table" do
            if anchor==plate then return true end
            anchor=anchor:GetParent()
        end
    end
    return false
end
local initial = {SoftTargetInteract="0", SoftTargetIconGameObject="0",
    SoftTargetNameplateInteract="0", SoftTargetInteractRange="10",
    nameplateGameObjectMaxDistance="12", SoftTargetInteractOnlyInRange="1",
    SoftTargetInteractArc="1", SoftTargetInteractRangeIsHard="1"}
if NS.SetInteractionEnabled then
    check("enable and restore all owned CVars", function()
        ForeverGlimmerDB={}
        NS.SetInteractionEnabled(true); eq(GetCVar("SoftTargetInteract"),"3")
        eq(GetCVar("SoftTargetIconGameObject"),"1")
        eq(GetCVar("SoftTargetNameplateInteract"),"0")
        eq(GetCVar("SoftTargetInteractRange"),"60")
        eq(GetCVar("nameplateGameObjectMaxDistance"),"60")
        eq(GetCVar("SoftTargetInteractOnlyInRange"),"0")
        eq(GetCVar("SoftTargetInteractArc"),"2")
        eq(GetCVar("SoftTargetInteractRangeIsHard"),"0")
        NS.SetInteractionEnabled(false)
        for key,val in pairs(initial) do eq(GetCVar(key),val) end
    end)
    check("range requests restore actual client-clamped values",function()
        QA.limits.softtargetinteractrange=15
        QA.limits.nameplategameobjectmaxdistance=28
        NS.SetInteractionEnabled(true)
        local range,plateRange=NS.GetInteractionRanges()
        eq(range,15); eq(plateRange,28)
        NS.SetInteractionEnabled(false)
        eq(GetCVar("SoftTargetInteractRange"),"10")
        eq(GetCVar("nameplateGameObjectMaxDistance"),"12")
        QA.limits={}
    end)
    check("respect an existing higher accepted range",function()
        SetCVar("SoftTargetInteractRange",75)
        SetCVar("nameplateGameObjectMaxDistance",90)
        NS.SetInteractionEnabled(true)
        local range,plateRange=NS.GetInteractionRanges()
        eq(range,75); eq(plateRange,90)
        NS.SetInteractionEnabled(false)
        eq(GetCVar("SoftTargetInteractRange"),"75")
        eq(GetCVar("nameplateGameObjectMaxDistance"),"90")
        SetCVar("SoftTargetInteractRange",10); SetCVar("nameplateGameObjectMaxDistance",12)
    end)
    check("skip missing or read-only range CVars",function()
        QA.cv.softtargetinteractrange=nil
        QA.readOnly.nameplategameobjectmaxdistance=true
        NS.SetInteractionEnabled(true)
        local range,plateRange=NS.GetInteractionRanges()
        eq(range,nil); eq(plateRange,12)
        eq(GetCVar("SoftTargetInteractArc"),"2")
        NS.SetInteractionEnabled(false)
        eq(GetCVar("SoftTargetInteractArc"),"1")
        QA.cv.softtargetinteractrange="10"; QA.readOnly={}
    end)
    check("respect player's range change after client clamps request",function()
        QA.limits.softtargetinteractrange=15
        NS.SetInteractionEnabled(true)
        SetCVar("SoftTargetInteractRange","13")
        NS.SetInteractionEnabled(false)
        eq(GetCVar("SoftTargetInteractRange"),"13")
        QA.limits={}; SetCVar("SoftTargetInteractRange","10")
    end)
    check("combat deferral applies only latest request",function()
        local originalWrites=#QA.writes
        QA.setCombat(true); NS.SetInteractionEnabled(true)
        eq(GetCVar("SoftTargetInteract"),"0")
        eq(#QA.writes,originalWrites); eq(GetCVar("SoftTargetInteractRange"),"10")
        NS.SetInteractionEnabled(false); QA.setCombat(false)
        NS.ApplyDeferredInteraction(); eq(GetCVar("SoftTargetInteract"),"0")
        QA.setCombat(true); NS.SetInteractionEnabled(true)
        QA.setCombat(false); NS.ApplyDeferredInteraction(); eq(GetCVar("SoftTargetInteract"),"3")
        eq(GetCVar("SoftTargetInteractRange"),"60"); eq(GetCVar("nameplateGameObjectMaxDistance"),"60")
        NS.SetInteractionEnabled(false)
    end)
    check("preserve player's edit to previously managed CVar",function()
        NS.SetInteractionEnabled(true); SetCVar("SoftTargetInteract","2")
        NS.RestoreInteraction(); eq(GetCVar("SoftTargetInteract"),"2")
        eq(GetCVar("SoftTargetIconGameObject"),"0")
        NS.SetInteractionEnabled(true); eq(GetCVar("SoftTargetInteract"),"2")
        NS.SetInteractionEnabled(false); SetCVar("SoftTargetInteract","0")
    end)
    check("recover previously saved interrupted session",function()
        ForeverGlimmerDB={interactionCVars={SoftTargetInteract={before="0",applied="3"}}}
        SetCVar("SoftTargetInteract","3")
        NS.RestoreInteraction(); eq(GetCVar("SoftTargetInteract"),"0")
        eq(ForeverGlimmerDB.interactionCVars.SoftTargetInteract,nil)
    end)
end
local cases={
    {"quest",{kind="object",quest=true,cursor="cursor_gatherherbs_32"}},
    {"quest",{kind="object",cursor="cursor_questinteract_32"}},
    {"herb",{kind="object",cursor="cursor_gatherherbs_32"}},
    {"ore",{kind="object",cursor="crosshair_mine_32"}},
    {"treasure",{kind="object",id=2843}},
    {"loot",{kind="creature",dead=true,lootable=true}},
    {"fish",{kind="object",id=35591}},
    {"mail",{kind="object",id=142102,cursor="cursor_interact_32"}},
    {"interact",{kind="object",name="Odd old lever"}},
}
if NS.Detect then
    for index,case in ipairs(cases) do check("detect "..index.." "..case[1],function()
        local p=QA.target(case[2]); local category,plate=NS.Detect()
        eq(category,case[1]); eq(plate,p)
    end) end
    for _,kind in ipairs({"creature","player"}) do check("reject plain "..kind,function()
        QA.target({kind=kind,quest=true}); eq(NS.Detect(),nil)
    end) end
    check("ignore empty corpse",function()
        QA.target({kind="creature",dead=true}); eq(NS.Detect(),nil)
    end)
    check("ignore vacant target",function() QA.target(nil); eq(NS.Detect(),nil) end)
    check("target with missing plate",function()
        QA.target({kind="object",plate=false}); local category,p=NS.Detect()
        eq(category,"interact"); eq(p,nil)
    end)
    check("discard forbidden plate",function()
        local p=QA.target({kind="object"}); p.forbidden=true
        local category,plate=NS.Detect(); eq(category,"interact"); eq(plate,nil)
    end)
    check("find equivalent nameplate token when direct lookup is empty",function()
        local p=QA.target({kind="object"})
        local original=C_NamePlate.GetNamePlateForUnit
        C_NamePlate.GetNamePlateForUnit=function() end
        local category,plate=NS.Detect()
        C_NamePlate.GetNamePlateForUnit=original
        eq(category,"interact"); eq(plate,p)
    end)
    check("do not attach to an unrelated plate during lookup",function()
        local p=QA.target({kind="object"}); p.unitToken="nameplate9"
        local original=C_NamePlate.GetNamePlateForUnit
        C_NamePlate.GetNamePlateForUnit=function() end
        local category,plate=NS.Detect()
        C_NamePlate.GetNamePlateForUnit=original
        eq(category,"interact"); eq(plate,nil)
    end)
    check("quest objective tooltip has precedence over generic object id",function()
        QA.target({kind="object",id=1731,lines={{type=Enum.TooltipDataLineType.QuestObjective}}})
        eq(NS.Detect(),"quest")
    end)
    check("detect using GUID even if UnitIsGameObject has no answer",function()
        QA.target({kind="object",id=1731})
        local original=UnitIsGameObject; UnitIsGameObject=nil
        local category=NS.Detect(); UnitIsGameObject=original
        eq(category,"ore")
    end)
    check("inaccessible identity with no other evidence stays clear",function()
        QA.target({kind="object"})
        local originalGUID,originalCheck=UnitGUID,UnitIsGameObject
        UnitGUID=function() return {_mockSecret=true} end
        UnitIsGameObject=function() return {_mockSecret=true} end
        local category=NS.Detect(); UnitGUID,UnitIsGameObject=originalGUID,originalCheck
        eq(category,nil)
    end)
    check("generic pickup gets universal hand",function()
        QA.target({kind="object",cursor="cursor_pickup_32"}); eq(NS.Detect(),"interact")
    end)
    check("mailbox templates work without a name, plate or mail cursor",function()
        for _,id in ipairs({32349,144129,650428,659829,703896}) do
            QA.target({kind="object",id=id,plate=false}); eq(NS.Detect(),"mail")
        end
    end)
    check("mail cursor variants and exact names identify unknown mailbox templates",function()
        for _,obj in ipairs({
            {cursor="cursor_mail_32"}, {cursor="crosshair_unablemail_32"},
            {name="Mailbox",cursor="cursor_interact_32"},
            {lines={{type=0,leftText="|cffffffffMailbox|r"}}},
        }) do
            obj.kind="object"; QA.target(obj); eq(NS.Detect(),"mail")
        end
    end)
    check("quest signals take priority over mailbox appearances",function()
        QA.target({kind="object",id=142075,quest=true,cursor="cursor_mail_32"})
        eq(NS.Detect(),"quest")
        QA.target({kind="object",name="Mailbox",cursor="cursor_questinteract_32"})
        eq(NS.Detect(),"quest")
    end)
    check("unrelated objects and living NPCs do not receive an envelope",function()
        QA.target({kind="object",id=560882,name="Mailbox Key",lines={{leftText="Key"},{leftText="Mailbox"}}})
        eq(NS.Detect(),"interact")
        QA.target({kind="creature",name="Mailbox",cursor="cursor_mail_32"})
        eq(NS.Detect(),nil)
    end)
    check("non-numeric GUID fields allow known object template",function()
        QA.target({kind="object"}); local original=UnitGUID
        UnitGUID=function() return "GameObject-X-y-Z-Q-35591-ABC" end
        local category=NS.Detect(); UnitGUID=original; eq(category,"fish")
    end)
    check("plate-only public object and quest evidence",function()
        QA.target({kind="object"})
        local id,obj,quest=UnitGUID,UnitIsGameObject,C_QuestLog.UnitIsRelatedToActiveQuest
        UnitGUID=function() end
        UnitIsGameObject=function(u) return u=="nameplate5" end
        C_QuestLog.UnitIsRelatedToActiveQuest=function(u) return u=="nameplate5" end
        local category=NS.Detect()
        UnitGUID,UnitIsGameObject,C_QuestLog.UnitIsRelatedToActiveQuest=id,obj,quest
        eq(category,"quest")
    end)
    check("plate icon classifies when a cursor probe is unsupported",function()
        QA.target({kind="object",cursor="cursor_gatherherbs_32"})
        local original=SetUnitCursorTexture; SetUnitCursorTexture=nil
        local category=NS.Detect(); SetUnitCursorTexture=original; eq(category,"herb")
    end)
    check("similar names do not turn arbitrary props into treasure",function()
        QA.target({kind="object",name="Chestnut Tree"}); eq(NS.Detect(),"interact")
    end)
    check("protected quest signal doesn't mark generic object",function()
        QA.target({kind="object",quest={_mockSecret=true}})
        eq(NS.Detect(),"interact")
    end)
    for _,id in ipairs({656160,656161,657382}) do
        check("Forever herb template "..id.." with a plain interact cursor",function()
            QA.target({kind="object",id=id,cursor="cursor_interact_32"})
            eq(NS.Detect(),"herb")
        end)
    end
    check("Forever herb variant names remain identifiable when object ID is unknown",function()
        for _,title in ipairs({"Wilted Peacebloom","Stunted Silverleaf"}) do
            QA.target({kind="object",name=title,cursor="cursor_interact_32"}); eq(NS.Detect(),"herb")
        end
    end)
    check("node name available only on the current plate or selected object's tooltip title",function()
        local p=QA.target({kind="object",cursor="cursor_interact_32"})
        p.UnitFrame.name=p.UnitFrame:CreateFontString()
        p.UnitFrame.name:SetText("Poor Copper Vein")
        eq(NS.Detect(),"ore")
        QA.target({kind="object",cursor="cursor_interact_32",
            lines={{type=0,leftText="Stunted Silverleaf"}}})
        eq(NS.Detect(),"herb")
    end)
    check("same-object gathering skill requirement recognises unidentified herb",function()
        QA.target({kind="object",cursor="cursor_interact_32",lines={
            {type=0,leftText="Unidentified Plant"},
            {type=0,leftText="|cffff2020Requires Herbalism (15)|r"},
        }}); eq(NS.Detect(),"herb")
    end)
    check("flavour text, unrelated names and secret tooltips supply no herb evidence",function()
        for _,line in ipairs({"This flower was used in Herbalism.",{_mockSecret=true}}) do
            QA.target({kind="object",name="Wilted Peacebloom Painting",cursor="cursor_interact_32",
                lines={{type=0,leftText="Old Sign"},{type=0,leftText=line}}})
            eq(NS.Detect(),"interact")
        end
    end)
    check("quest-tagged plants and plain-cursor copper retain their specific categories",function()
        QA.target({kind="object",id=656160,quest=true,cursor="cursor_interact_32"})
        eq(NS.Detect(),"quest")
        QA.target({kind="object",id=1731,cursor="cursor_interact_32",lines={{type=0,leftText="Copper Vein"}}})
        eq(NS.Detect(),"ore")
    end)
    check("unfamiliar deposit with mining skill requirement gets ore even without a trained profession",function()
        QA.target({kind="object",name="Unfamiliar Deposit",cursor="cursor_interact_32",
            lines={{type=0,leftText="Unfamiliar Deposit"},{type=0,leftText="Requires Mining (15)"}}})
        eq(NS.Detect(),"ore")
        QA.target({kind="object",name="Mining Supplies",cursor="cursor_interact_32",
            lines={{type=0,leftText="Mining Supplies"},{type=0,leftText="Ask a Mining trainer."}}})
        eq(NS.Detect(),"interact")
    end)
    check("Forever Poor Copper Vein and later Mithril Deposit keep ore icon on a generic cursor",function()
        for _,fixture in ipairs({
            {id=562111}, {name="Poor Copper Vein"}, {id=2040}, {name="Mithril Deposit"},
        }) do
            fixture.kind="object"; fixture.cursor="cursor_interact_32"
            QA.target(fixture); eq(NS.Detect(),"ore")
        end
    end)
    check("hover tooltip is used only for the same verified object",function()
        QA.target({kind="object",cursor="cursor_interact_32"})
        local originalCursor,originalIsUnit,originalGuid=C_TooltipInfo.GetWorldCursor,UnitIsUnit,UnitGUID
        local hoverName="Wilted Peacebloom"
        C_TooltipInfo.GetWorldCursor=function()
            return {type=4,lines={{type=0,leftText=hoverName}}}
        end
        local matched=false
        UnitIsUnit=function(a,b)
            if a=="mouseover" or b=="mouseover" then return matched end
            return originalIsUnit(a,b)
        end
        UnitGUID=function(u)
            if u=="mouseover" then return matched==true and originalGuid("softinteract") or nil end
            return originalGuid(u)
        end
        eq(NS.Detect(),"interact")
        matched={_mockSecret=true}; eq(NS.Detect(),"interact")
        matched=true; eq(NS.Detect(),"herb")
        matched=false; hoverName="Copper Vein"; eq(NS.Detect(),"interact")
        matched=true; eq(NS.Detect(),"ore")
        C_TooltipInfo.GetWorldCursor,UnitIsUnit,UnitGUID=originalCursor,originalIsUnit,originalGuid
    end)
end
if NS.SetCategory and NS.SetEnabled then
    QA.target(nil); ForeverGlimmerDB=nil
    QA.fire("ADDON_LOADED","ForeverGlimmer"); QA.fire("PLAYER_LOGIN"); QA.fire("PLAYER_ENTERING_WORLD")
    QA.advance(.5)
    local marker=assert(ForeverGlimmerMarker,"missing marker")
    check("idle login hides world marker",function() eq(marker:IsVisible(),false) end)
    check("new installation uses the larger default",function() eq(ForeverGlimmerDB.size,56) end)
    check("soft target event displays available marker before the next frame",function()
        local plate=QA.target({kind="object",id=1731})
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        assert(visibleArt(marker,"ore")); assert(hasAnchor(marker,plate))
        eq(marker:GetWidth(),56)
    end)
    local strataRank = { BACKGROUND=1, LOW=2, MEDIUM=3, HIGH=4, DIALOG=5,
        FULLSCREEN=6, FULLSCREEN_DIALOG=7, TOOLTIP=8 }
    local function above(frame, reference)
        local a,b=strataRank[frame:GetFrameStrata()],strataRank[reference:GetFrameStrata()]
        return a>b or (a==b and frame:GetFrameLevel()>reference:GetFrameLevel())
    end
    check("marker overlaps visible ore icon exactly, preserving its texture and visibility",function()
        local plate=QA.target({kind="object",cursor="crosshair_mine_32"})
        local native=plate.UnitFrame.SoftTargetFrame.Icon
        native:GetParent():SetFrameStrata("HIGH"); native:GetParent():SetFrameLevel(11)
        local atlas,texture=native:GetAtlas(),native:GetTexture()
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        local anchor,source,edge,x,y=marker:GetPoint(1)
        eq(anchor,"CENTER"); eq(source,native); eq(edge,"CENTER")
        eq(x or 0,0); eq(y or 0,0)
        eq(native:GetAtlas(),atlas); eq(native:GetTexture(),texture)
        eq(native:IsVisible(),true); eq(native:GetAlpha(),1)
        assert(above(marker,native:GetParent()),"Glimmer must render above the native icon")
    end)
    check("overlap accessible plate centre when its native icon is hidden",function()
        local plate=QA.target({kind="object",id=1731})
        plate:SetFrameStrata("HIGH"); plate:SetFrameLevel(19)
        plate.UnitFrame.SoftTargetFrame.Icon:Hide()
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        local anchor,source,edge,x,y=marker:GetPoint(1)
        eq(anchor,"CENTER"); eq(source,plate); eq(edge,"CENTER")
        eq(x or 0,0); eq(y or 0,0); assert(above(marker,plate))
        eq(plate.UnitFrame.SoftTargetFrame.Icon:IsShown(),false)
    end)
    local function wolf(y,scale)
        y=y or 400
        local plate=QA.target({kind="creature",dead=true,lootable=true})
        local frame=plate.UnitFrame
        QA.box(plate,280,y-25,520,y+6,scale)
        QA.box(frame,280,y-25,520,y+6,scale)
        frame.name=frame:CreateFontString()
        frame.name:SetText("Ragged Young Wolf")
        QA.box(frame.name,325,y,475,y+18,scale)
        local container=CreateFrame("Frame",nil,frame)
        frame.HealthBarsContainer=QA.box(container,285,y-24,515,y-2,scale)
        container.healthBar=QA.box(CreateFrame("StatusBar",nil,container),290,y-21,510,y-5,scale)
        local native=frame.SoftTargetFrame.Icon
        QA.box(native,388,y-12,412,y+12,scale)
        return plate,native
    end
    -- Derive the actual marker edges from its anchor, offsets, UI scale and
    -- dimensions. This checks rendered separation without assuming the
    -- implementation anchors to a particular one of the child regions.
    local function pointAt(edge,x,y,w,h)
        local xFraction=edge:find("LEFT") and 0 or (edge:find("RIGHT") and 1 or 0.5)
        local yFraction=edge:find("BOTTOM") and 0 or (edge:find("TOP") and 1 or 0.5)
        return x+w*xFraction,y+h*yFraction
    end
    local function drawnBox()
        local point,relative,other,x,y=marker:GetPoint(1)
        assert(relative and other,"marker needs one positioned anchor")
        local left,bottom,width,height=relative:GetRect()
        local sourceX,sourceY=pointAt(other,left,bottom,width,height)
        local s=marker:GetEffectiveScale()
        local relativeScale=relative:GetEffectiveScale()
        local selfX,selfY=pointAt(point,0,0,marker:GetWidth(),marker:GetHeight())
        local l=sourceX*relativeScale+((x or 0)-selfX)*s
        local b=sourceY*relativeScale+((y or 0)-selfY)*s
        return l,b,l+marker:GetWidth()*s,b+marker:GetHeight()*s
    end
    local function expectClearAbove(topEdge)
        local _,bottom=drawnBox()
        assert(bottom>topEdge,("marker bottom %.1f must clear visible top %.1f"):format(bottom,topEdge))
    end
    local function isNativeCentre(native)
        local point,relative,other,x,y=marker:GetPoint(1)
        return point=="CENTER" and relative==native and other=="CENTER" and (x or 0)==0 and (y or 0)==0
    end
    check("96-pixel loot pouch clears the whole visible wolf name and health bar",function()
        QA.command("size 96")
        local p=wolf()
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        assert(visibleArt(marker,"loot")); assert(hasAnchor(marker,p)); eq(marker:GetWidth(),96)
        expectClearAbove(418)
        QA.command("size 56")
    end)
    check("native loot icon with clear vertical space keeps exact overlay",function()
        local p,native=wolf()
        QA.box(native,388,490,412,514)
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        assert(isNativeCentre(native))
    end)
    check("nameplate protection uses marker extent and mixed-scale screen coordinates",function()
        local p,native=wolf(400,.7)
        UIParent.effectiveScale=.85
        QA.box(native,388,434,412,458,.7)
        QA.command("size 96")
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        expectClearAbove(418)
        QA.command("size 16")
        assert(isNativeCentre(native),"small marker has enough space to keep exact overlap")
        UIParent.effectiveScale=nil; QA.command("size 56")
    end)
    check("separated native icon at the side of the bar keeps exact overlay",function()
        local p,native=wolf()
        QA.box(native,620,389,644,413)
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        assert(isNativeCentre(native))
    end)
    check("hidden native icon uses visible topmost label or bar",function()
        local p,native=wolf()
        native:Hide()
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        expectClearAbove(418)
        p.UnitFrame.name:Hide()
        local highBar=QA.box(p.UnitFrame.HealthBarsContainer.healthBar,310,401,490,452)
        p.UnitFrame.healthBar=highBar
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED"); expectClearAbove(452)
    end)
    check("fully transparent name and hidden bars do not displace a gathering icon",function()
        local p=QA.target({kind="object",cursor="cursor_gatherherbs_32"})
        local frame=p.UnitFrame
        frame.name=QA.box(frame:CreateFontString(),310,408,490,440)
        frame.name:SetText("Herb"); frame.name:SetAlpha(0)
        frame.healthBar=QA.box(CreateFrame("StatusBar",nil,frame),300,390,500,415)
        frame.healthBar:Hide()
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        assert(isNativeCentre(frame.SoftTargetFrame.Icon)); eq(frame.healthBar:IsShown(),false)
    end)
    check("unavailable corpse chrome avoids the middle of the nameplate",function()
        local p,native=wolf()
        p.UnitFrame.name=nil
        p.UnitFrame.HealthBarsContainer=nil
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        assert(hasAnchor(marker,p)); expectClearAbove(406)
    end)
    check("restricted geometry still yields a safe relative anchor",function()
        local p,native=wolf()
        p.UnitFrame.name.geometryError=true
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        assert(visibleArt(marker,"loot")); assert(hasAnchor(marker,p))
        local point,relative,other=marker:GetPoint(1)
        assert(point~="CENTER" or relative~=native,"restricted geometry cannot prove native centre clear")
        p.UnitFrame.name.geometryError=nil
        local _,bottom=drawnBox()
        assert(bottom>418,"safe relative anchor also clears the undisclosed name bounds")
    end)
    check("loot on a custom plate without a label or bar fits at either edge",function()
        local p=QA.target({kind="creature",dead=true,lootable=true})
        QA.box(p,300,1040,500,1065)
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        local _,bottom,_,top=drawnBox()
        assert(top<1040 and bottom>=0)
        QA.box(p,300,10,500,35)
        NS.SetIconHeight("loot",-45)
        _,bottom,_,top=drawnBox()
        assert(bottom>35 and top<=1080)
        NS.SetIconHeight("loot",0)
    end)
    check("zero-height gathering marker stays on screen at both edges and recentres",function()
        QA.command("size 56")
        local p=QA.target({kind="object",id=1731})
        local native=p.UnitFrame.SoftTargetFrame.Icon
        QA.box(native,388,1053,412,1077)
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        assert(visibleArt(marker,"ore"))
        local _,bottom,_,top=drawnBox()
        eq(bottom,1024); eq(top,1080)
        QA.box(native,388,3,412,27)
        QA.advance(.4)
        _,bottom,_,top=drawnBox()
        eq(bottom,0); eq(top,56)
        QA.box(native,388,390,412,414)
        QA.advance(.4)
        assert(isNativeCentre(native))
    end)
    check("marker goes below the plate when there is insufficient room above",function()
        QA.command("size 96")
        local p=wolf(1050)
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        assert(hasAnchor(marker,p))
        local _,bottom,_,top=drawnBox()
        assert(bottom>=0 and top<1026,"screen-edge placement must clear the lowest visible chrome")
        QA.command("size 56")
    end)
    check("visible name appearing after target retries triggers a new safe placement",function()
        local p,native=wolf()
        QA.box(native,388,463,412,487)
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED"); QA.advance(1)
        assert(isNativeCentre(native))
        QA.box(p.UnitFrame.name,333,462,467,485)
        QA.advance(1)
        expectClearAbove(485)
    end)
    check("preliminary hand upgrades on late quest data and delayed plate",function()
        QA.target({kind="object",plate=false})
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        assert(visibleArt(marker,"interact"))
        QA.advance(.30)
        local plate=QA.target({kind="object",id=333,quest=true})
        QA.advance(.55)
        assert(visibleArt(marker,"quest")); assert(hasAnchor(marker,plate))
    end)
    check("delayed quest metadata upgrades already anchored unknown object",function()
        local object={kind="object"}
        local plate=QA.target(object)
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        assert(visibleArt(marker,"interact")); assert(hasAnchor(marker,plate))
        QA.advance(.40); object.quest=true; QA.advance(.4)
        assert(visibleArt(marker,"quest")); assert(hasAnchor(marker,plate))
    end)
    check("pending retries cannot revive a cleared target",function()
        QA.target({kind="object",plate=false}); QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        QA.advance(.15); QA.target(nil); QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        eq(marker:IsVisible(),false); QA.advance(1); eq(marker:IsVisible(),false)
    end)
    for _,node in ipairs({{"herb","Herbalism",84},{"ore","Mining",68}}) do
        local key,skill,size=unpack(node)
        check(key.." marker replaces hand when the selected object's profession data arrives",function()
            NS.SetCategorySize(key,size); NS.SetCategorySize("interact",24)
            local object={kind="object",cursor="cursor_interact_32",lines={{type=0,leftText="Unknown Node"}}}
            QA.target(object); QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
            assert(visibleArt(marker,"interact")); eq(marker:GetWidth(),24)
            object.lines[2]={type=0,leftText="Requires "..skill.." (15)"}
            QA.advance(.4); assert(visibleArt(marker,key)); eq(marker:GetWidth(),size)
            NS.SetCategorySize(key,nil); NS.SetCategorySize("interact",nil)
        end)
        check("stable target upgrades to "..key.." after retries expire and silent data arrives",function()
            NS.SetCategory("interact",key=="herb")
            local object={kind="object",cursor="cursor_interact_32",lines={{type=0,leftText="Unknown Resource"}}}
            QA.target(object); QA.fire("PLAYER_SOFT_INTERACT_CHANGED"); QA.advance(2)
            if key=="herb" then assert(visibleArt(marker,"interact")) else eq(marker:IsVisible(),false) end
            object.lines[2]={type=0,leftText="Requires "..skill.." (1)"}
            QA.advance(.65); assert(visibleArt(marker,key))
            NS.SetCategory("interact",true)
        end)
    end
    check("watchdog replaces and removes targets when events are missed",function()
        newTarget({kind="object",id=1731}); QA.advance(1)
        local nextPlate=QA.target({kind="object",id=1617})
        QA.advance(.10)
        assert(visibleArt(marker,"herb")); assert(hasAnchor(marker,nextPlate))
        QA.target(nil); QA.advance(.10); eq(marker:IsVisible(),false)
    end)
    check("watchdog stays dormant during combat or while outside world",function()
        newTarget({kind="object",id=1731})
        QA.setCombat(true); QA.fire("PLAYER_REGEN_DISABLED")
        QA.target({kind="object",id=1617}); QA.advance(1); eq(marker:IsVisible(),false)
        QA.setCombat(false); QA.fire("PLAYER_REGEN_ENABLED"); assert(visibleArt(marker,"herb"))
        QA.fire("PLAYER_LEAVING_WORLD")
        QA.target({kind="object",id=1731}); QA.advance(1); eq(marker:IsVisible(),false)
        QA.fire("PLAYER_ENTERING_WORLD"); assert(visibleArt(marker,"ore"))
    end)
    check("disabled addon stays dormant across target and nameplate changes",function()
        newTarget({kind="object",id=1731}); QA.command("off")
        QA.target({kind="object",id=1617}); QA.fire("NAME_PLATE_UNIT_ADDED","nameplate5")
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED"); QA.advance(1); eq(marker:IsVisible(),false)
        QA.command("on"); assert(visibleArt(marker,"herb"))
    end)
    for _,case in ipairs(cases) do check("live event selects "..case[1],function()
        QA.newMail = case[1] == "mail"
        local p=newTarget(case[2]); eq(marker:IsVisible(),true)
        assert(visibleArt(marker,case[1]),"visible texture mismatch")
        assert(hasAnchor(marker,p),"marker did not follow target plate")
    end) end
    check("screen fallback is labelled",function()
        newTarget({kind="object",quest=true,plate=false})
        assert(visibleArt(marker,"quest")); assert(region(marker,function(r)
            return r:IsVisible() and r.kind=="FontString" and type(r.text)=="string" and r.text~=""
        end),"missing screen label")
    end)
    check("clear lost target",function()
        newTarget(nil); eq(marker:IsVisible(),false)
    end)
    check("recycled plate detached synchronously and replacement re-anchored",function()
        local p=newTarget({kind="object",quest=true})
        assert(hasAnchor(marker,p)); QA.target(nil)
        QA.fire("NAME_PLATE_UNIT_REMOVED","nameplate5")
        eq(marker:IsVisible(),false); assert(not hasAnchor(marker,p))
        local replacement=QA.target({kind="object",cursor="cursor_gatherherbs_32"})
        QA.fire("NAME_PLATE_UNIT_ADDED","nameplate5"); QA.advance(.4)
        assert(visibleArt(marker,"herb")); assert(hasAnchor(marker,replacement))
    end)
    check("world change clears old plate and refreshes current target",function()
        QA.fire("PLAYER_LEAVING_WORLD"); eq(marker:IsVisible(),false)
        QA.target({kind="object",cursor="cursor_mine_32"})
        QA.fire("PLAYER_ENTERING_WORLD"); QA.advance(.4); assert(visibleArt(marker,"ore"))
    end)
    check("category persists and controls current marker",function()
        newTarget({kind="object",quest=true}); NS.SetCategory("quest",false)
        QA.advance(.4); eq(marker:IsVisible(),false); eq(ForeverGlimmerDB.categories.quest,false)
        NS.SetCategory("quest",true); QA.advance(.4); eq(marker:IsVisible(),true)
    end)
    check("disable and enable through slash",function()
        QA.command("off"); QA.advance(.4); eq(marker:IsVisible(),false)
        eq(GetCVar("SoftTargetInteract"),"0")
        QA.command("on"); QA.advance(.4); eq(marker:IsVisible(),true)
        eq(GetCVar("SoftTargetInteract"),"3")
    end)
    check("combat suppresses then refreshes marker",function()
        QA.setCombat(true); QA.fire("PLAYER_REGEN_DISABLED"); QA.advance(.4)
        eq(marker:IsVisible(),false); QA.setCombat(false); QA.fire("PLAYER_REGEN_ENABLED")
        QA.advance(.4); eq(marker:IsVisible(),true)
    end)
    check("slash size and opacity",function()
        QA.command("size 32"); QA.command("opacity 75"); QA.advance(.4)
        eq(ForeverGlimmerDB.size,32); eq(ForeverGlimmerDB.opacity,75)
        eq(marker:GetWidth(),32); eq(marker:GetAlpha(),.75)
    end)
    check("size command permits 96 and clamps both ends",function()
        for _,pair in ipairs({{96,96},{110,96},{2,16},{32,32}}) do
            QA.command("size "..pair[1]); eq(ForeverGlimmerDB.size,pair[2])
            eq(marker:GetWidth(),pair[2])
        end
    end)
    check("category size inherits global and keeps its own override during global edits",function()
        QA.command("size 52")
        eq(NS.GetIconSize("herb"),52); eq(NS.GetIconSize("loot"),52)
        QA.command("size loot 32")
        eq(NS.GetIconSize("loot"),32); eq(ForeverGlimmerDB.categorySizes.loot,32)
        QA.command("size 84")
        eq(NS.GetIconSize("loot"),32); eq(NS.GetIconSize("ore"),84)
        newTarget({kind="object",id=1731}); eq(marker:GetWidth(),84)
        newTarget({kind="creature",dead=true,lootable=true}); eq(marker:GetWidth(),32)
        QA.command("size loot default")
        eq(NS.GetIconSize("loot"),84); eq(ForeverGlimmerDB.categorySizes.loot,nil)
        eq(marker:GetWidth(),84); QA.command("size 32")
    end)
    check("category size is bounded independently for every category",function()
        for _,cat in ipairs(NS.categories) do
            NS.SetCategorySize(cat.key,3); eq(NS.GetIconSize(cat.key),16)
            NS.SetCategorySize(cat.key,222); eq(NS.GetIconSize(cat.key),96)
            eq(ForeverGlimmerDB.size,32)
            NS.SetCategorySize(cat.key,nil); eq(NS.GetIconSize(cat.key),32)
        end
    end)
    check("collision uses effective per-category size on immediate setting edits",function()
        local p,native=wolf()
        QA.box(native,388,434,412,458)
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        assert(isNativeCentre(native)); eq(marker:GetWidth(),32)
        NS.SetCategorySize("loot",96)
        eq(marker:GetWidth(),96); expectClearAbove(418)
        NS.SetSize(16); eq(marker:GetWidth(),96); expectClearAbove(418)
        NS.SetCategorySize("loot",nil)
        eq(marker:GetWidth(),16); assert(isNativeCentre(native))
        QA.command("size 32")
    end)
    check("status tells the player",function()
        local n=#QA.chats; QA.command("status"); assert(#QA.chats>n)
    end)
    check("inspect includes only readable object details and handles an empty target",function()
        QA.target({kind="object",id=9999999,name="Unknown Plant",cursor="cursor_interact_32"})
        local n=#QA.chats
        QA.command("inspect")
        assert(#QA.chats>n)
        local text=table.concat(QA.chats," ",n+1)
        assert(text:find("Unknown Plant",1,true)); assert(text:find("9999999",1,true))
        assert(text:lower():find("interact",1,true))
        assert(not text:find(UnitGUID("softinteract"),1,true))
        QA.target(nil); n=#QA.chats; QA.command("inspect"); assert(#QA.chats>n)
    end)
    check("persistent gallery lists every glyph",function()
        QA.command("preview"); QA.advance(2)
        local panel=assert(ForeverGlimmerPanel); assert(panel:IsVisible())
        for _,key in ipairs({"quest","interact","herb","ore","treasure","loot","fish","mail"}) do
            assert(visibleArt(panel,key),"no "..key.." preview")
        end
        QA.command("preview"); QA.advance(5); assert(panel:IsVisible())
        panel:Hide(); eq(panel:IsVisible(),false)
        QA.command(""); eq(panel:IsVisible(),true); panel:Hide()
    end)
    check("interaction warning and targeted repair",function()
        QA.command("")
        local button=assert(ForeverGlimmerRepairButton)
        assert(not button:IsVisible())
        local n=#QA.chats
        SetCVar("SoftTargetInteract",0)
        QA.fire("CVAR_UPDATE","softTargetInteract")
        QA.fire("CVAR_UPDATE","SoftTargetInteract")
        eq(#QA.chats,n+1)
        assert(button:IsVisible() and QA.chats[n+1]:find("Repair Interaction Settings"))
        QA.setCombat(true)
        button.scripts.OnClick(button)
        QA.setCombat(false)
        eq(GetCVar("SoftTargetInteract"),"0")
        QA.readOnly.softtargetinteract=true
        button.scripts.OnClick(button)
        QA.readOnly.softtargetinteract=nil
        assert(button:IsVisible())
        local arc=GetCVar("SoftTargetInteractArc")
        SetCVar("SoftTargetInteractArc",1)
        button.scripts.OnClick(button)
        eq(GetCVar("SoftTargetInteractArc"),"1")
        SetCVar("SoftTargetInteractArc",arc)
        eq(GetCVar("SoftTargetInteract"),"3")
        assert(not button:IsVisible())
        ForeverGlimmerPanel:Hide()
    end)
    check("panel checkbox, master, stepper and close handlers",function()
        QA.command(""); local panel=ForeverGlimmerPanel
        local function clickForText(parent,text)
            local row=assert(region(parent,function(r) return r.text==text end))
            local button=row:GetParent(); assert(button.scripts.OnClick); button.scripts.OnClick(button)
        end
        clickForText(panel,"Quest"); eq(ForeverGlimmerDB.categories.quest,false)
        clickForText(panel,"Quest"); eq(ForeverGlimmerDB.categories.quest,true)
        clickForText(panel,"Markers on"); eq(ForeverGlimmerDB.enabled,false)
        clickForText(panel,"Markers off"); eq(ForeverGlimmerDB.enabled,true)
        local sizeGroup=region(panel,function(r) return r.text=="Icon size" end):GetParent()
        local opacityGroup=region(panel,function(r) return r.text=="Opacity" end):GetParent()
        clickForText(sizeGroup,"+"); eq(ForeverGlimmerDB.size,34)
        clickForText(opacityGroup,"+"); eq(ForeverGlimmerDB.opacity,80)
        assert(UISpecialFrames[1]=="ForeverGlimmerPanel")
        clickForText(panel,"X"); assert(not panel:IsVisible())
    end)
    check("maximum size preview fits in its sample frame and tracks hovered category",function()
        QA.command("size 96"); QA.command("preview")
        local panel=ForeverGlimmerPanel
        local oreLabel=assert(region(panel,function(r) return r.text=="Ore" end))
        local row=oreLabel:GetParent(); row.scripts.OnEnter(row)
        local sample=assert(region(panel,function(r)
            return r.kind=="Texture" and r:GetWidth()==96 and r:IsVisible() and r.texture==NS.IconPath("ore")
        end))
        assert(sample:GetParent():GetWidth()>=96 and sample:GetParent():GetHeight()>=96)
        assert(visibleArt(row,"ore"):GetWidth() <= row:GetHeight())
        QA.command("size 40"); eq(sample:GetWidth(),40)
        eq(sample:GetTexture(),NS.IconPath("ore"))
        panel:Hide()
    end)
    check("size slider edits defaults, categories, and resets without changing visibility",function()
        NS.SetSize(56); NS.SetCategorySize("loot",nil); NS.SetCategorySize("herb",nil)
        QA.command("preview")
        local panel=ForeverGlimmerPanel
        local slider=assert(ForeverGlimmerSizeSlider)
        local all=assert(ForeverGlimmerSizeAll); all.scripts.OnClick(all)
        local lo,hi=slider:GetMinMaxValues(); eq(lo,16); eq(hi,96); eq(slider.step,1)
        slider:SetValue(60); eq(ForeverGlimmerDB.size,60)
        local loot=assert(ForeverGlimmerSize_loot); loot.scripts.OnClick(loot)
        eq(ForeverGlimmerDB.categories.loot,true); eq(ForeverGlimmerDB.categorySizes.loot,nil)
        eq(slider:GetValue(),60)
        slider:SetValue(92); eq(NS.GetIconSize("loot"),92); eq(ForeverGlimmerDB.size,60)
        local oreLabel=region(panel,function(r) return r.text=="Ore" end); local oreRow=oreLabel:GetParent()
        oreRow.scripts.OnEnter(oreRow)
        local sample=region(panel,function(r) return r.kind=="Texture" and r:GetWidth()==92 and r.texture==NS.IconPath("loot") end)
        assert(sample and sample:IsVisible(),"selected category preview is pinned")
        local style = ForeverGlimmerStyle
        local original = NS.IconPath("loot")
        for _, suffix in ipairs({"-badge","-gem",""}) do
            style.scripts.OnClick(style)
            eq(sample.texture,original..suffix)
            eq(NS.db.iconStyles.ore,nil)
        end
        all.scripts.OnClick(all); slider:SetValue(74)
        eq(NS.GetIconSize("loot"),92); eq(NS.GetIconSize("ore"),74)
        loot.scripts.OnClick(loot)
        local reset=ForeverGlimmerSizeReset; reset.scripts.OnClick(reset)
        eq(ForeverGlimmerDB.categorySizes.loot,nil); eq(NS.GetIconSize("loot"),74); eq(slider:GetValue(),74)
        NS.SetSize(56); eq(slider:GetValue(),56); eq(ForeverGlimmerDB.categorySizes.loot,nil)
        all.scripts.OnClick(all); panel:Hide()
    end)
    check("Blizzard AddOns options opens the same slider panel and registers once",function()
        assert(#QA.settings==1,"expected one AddOns settings entry")
        local entry=QA.settings[1]; eq(entry.name,"Forever Glimmer")
        NS.RegisterOptions(); eq(#QA.settings,1)
        local panel=ForeverGlimmerPanel; panel:Hide(); SettingsPanel:Show()
        entry.canvas:Show()
        local open=assert(ForeverGlimmerOpenIconSettings)
        eq(open:GetParent(),entry.canvas); assert(open:IsVisible())
        open.scripts.OnClick(open)
        eq(panel:IsVisible(),true); eq(SettingsPanel:IsVisible(),false)
        assert(ForeverGlimmerSizeSlider:IsVisible())
        panel:Hide()
    end)
    local function clickMinimap(button)
        if button.scripts.OnMouseDown then button.scripts.OnMouseDown(button,"LeftButton") end
        if button.scripts.OnMouseUp then button.scripts.OnMouseUp(button,"LeftButton") end
        button.scripts.OnClick(button,"LeftButton")
    end
    local function cursorRelativeToMap(x,y)
        local mx,my=Minimap:GetCenter()
        local scale=Minimap:GetEffectiveScale()
        QA.cursorX,QA.cursorY=(mx+x)*scale,(my+y)*scale
    end
    local function offsets(button)
        local p,relative,to,x,y=button:GetPoint(1)
        assert(relative==Minimap and p=="CENTER" and to=="CENTER","button must stay anchored to map centre")
        return x,y
    end
    check("minimap button created once, with Glimmer artwork, no idle updates",function()
        local b=assert(ForeverGlimmerMinimapButton)
        eq(b:GetParent(),Minimap); assert(b:IsVisible()); assert(visibleArt(b,"quest"))
        eq(b:GetScript("OnUpdate"),nil)
        local count=#QA.frames; NS.RegisterMinimap()
        eq(ForeverGlimmerMinimapButton,b); eq(#QA.frames,count)
        local x,y=offsets(b); assert(x*x+y*y>50*50 and x*x+y*y<110*110)
    end)
    check("minimap button opens the shared global size slider with world markers off",function()
        local b=ForeverGlimmerMinimapButton
        NS.SetSize(58); NS.SetCategorySize("loot",87); NS.SetEnabled(false)
        QA.command("preview")
        ForeverGlimmerSize_loot.scripts.OnClick(ForeverGlimmerSize_loot)
        eq(ForeverGlimmerSizeSlider:GetValue(),87)
        ForeverGlimmerPanel:Hide(); assert(b:IsVisible())
        clickMinimap(b)
        assert(ForeverGlimmerPanel:IsVisible() and ForeverGlimmerSizeSlider:IsVisible())
        eq(ForeverGlimmerSizeSlider:GetValue(),58); eq(ForeverGlimmerDB.enabled,false)
        ForeverGlimmerSizeSlider:SetValue(62)
        eq(NS.GetIconSize(nil),62); eq(NS.GetIconSize("loot"),87)
        ForeverGlimmerPanel:Hide(); NS.SetCategorySize("loot",nil); NS.SetEnabled(true)
    end)
    check("minimap tooltip describes click and drag and disappears on leave",function()
        local b=ForeverGlimmerMinimapButton
        b.scripts.OnEnter(b)
        assert(GameTooltip:IsVisible()); eq(GameTooltip:GetOwner(),b)
        local lines=(GameTooltip.text or "").." "..table.concat(GameTooltip.lines or {}," ")
        assert(lines:lower():find("size",1,true)); assert(lines:lower():find("drag",1,true))
        b.scripts.OnLeave(b); assert(not GameTooltip:IsVisible())
    end)
    check("dragging at a scaled cursor location saves a rim position without opening sizing",function()
        local b=ForeverGlimmerMinimapButton
        Minimap.effectiveScale=.7
        cursorRelativeToMap(-200,0)
        if b.scripts.OnMouseDown then b.scripts.OnMouseDown(b,"LeftButton") end
        b.scripts.OnDragStart(b,"LeftButton"); QA.advance(.15)
        b.scripts.OnDragStop(b,"LeftButton")
        if b.scripts.OnMouseUp then b.scripts.OnMouseUp(b,"LeftButton") end
        b.scripts.OnClick(b,"LeftButton")
        assert(not ForeverGlimmerPanel:IsVisible(),"a drag release opened settings")
        local x,y=offsets(b); assert(x< -50 and x> -110 and math.abs(y)<1)
        assert(type(ForeverGlimmerDB.minimapAngle)=="number")
        eq(b:GetScript("OnUpdate"),nil); QA.advance(.4)
        clickMinimap(b); assert(ForeverGlimmerPanel:IsVisible(),"a real click after dragging was lost")
        ForeverGlimmerPanel:Hide(); Minimap.effectiveScale=nil
    end)
    check("hiding a dragged minimap button stops tracking without closing unrelated tips",function()
        local b=ForeverGlimmerMinimapButton
        cursorRelativeToMap(200,0)
        b.scripts.OnDragStart(b,"LeftButton"); assert(b:GetScript("OnUpdate"))
        GameTooltip:SetOwner(UIParent); GameTooltip:Show(); b:Hide()
        eq(b:GetScript("OnUpdate"),nil); assert(GameTooltip:IsVisible())
        b:Show(); GameTooltip:Hide()
    end)
    check("square map uses its corner rather than the circular diagonal",function()
        local b=ForeverGlimmerMinimapButton
        local function drag(shape)
            QA.mapShape=shape; cursorRelativeToMap(150,150)
            b.scripts.OnDragStart(b,"LeftButton"); QA.advance(.1); b.scripts.OnDragStop(b,"LeftButton")
            return offsets(b)
        end
        local roundX,roundY=drag("ROUND")
        local squareX,squareY=drag("SQUARE")
        assert(roundX>0 and roundY>0 and squareX>roundX+8 and squareY>roundY+8)
        QA.mapShape="ROUND"
    end)
    check("button remains on new minimap rim after a map resize",function()
        local b=ForeverGlimmerMinimapButton
        cursorRelativeToMap(200,0)
        b.scripts.OnDragStart(b,"LeftButton"); QA.advance(.1); b.scripts.OnDragStop(b,"LeftButton")
        local previousX=offsets(b)
        QA.box(Minimap,1450,625,1710,825); QA.advance(.2)
        local x,y=offsets(b); assert(x>previousX+35 and math.abs(y)<1)
        eq(b:GetScript("OnUpdate"),nil)
        QA.box(Minimap,1500,650,1660,810)
    end)
    check("each category has an independent signed height with inclusive limits",function()
        for _,category in ipairs(NS.categories) do
            eq(NS.GetIconHeight(category.key),0)
            eq(NS.ShouldHideNativeIcon(category.key),category.key=="herb")
        end
        for i,category in ipairs(NS.categories) do
            NS.SetIconHeight(category.key,-300); eq(NS.GetIconHeight(category.key),-120)
            NS.SetIconHeight(category.key,300); eq(NS.GetIconHeight(category.key),120)
            NS.SetIconHeight(category.key,i*10-32)
        end
        for i,category in ipairs(NS.categories) do
            eq(NS.GetIconHeight(category.key),i*10-32)
            NS.SetIconHeight(category.key,0)
        end
    end)
    check("live herb and ore heights reposition only the selected category",function()
        local herb=newTarget({kind="object",id=1617})
        local _,baseline=drawnBox()
        NS.SetIconHeight("herb",-59)
        local _,low=drawnBox(); eq(low,baseline-59)
        NS.SetIconHeight("ore",33)
        local _,still=drawnBox(); eq(still,low)
        QA.advance(1); local _,afterRetry=drawnBox(); eq(afterRetry,low)
        eq(select(2,marker:GetPoint()),herb.UnitFrame.SoftTargetFrame.Icon)
        newTarget({kind="object",id=1731})
        local _,ore=drawnBox(); eq(ore,baseline+33)
        NS.SetIconHeight("herb",0); NS.SetIconHeight("ore",0)
    end)
    check("height collision clears name and bar below or above at the bottom of the screen",function()
        NS.SetCategorySize("loot",56)
        wolf(400,.72); QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        NS.SetIconHeight("loot",-8)
        local _,bottom,_,top=drawnBox(); assert(bottom>=0 and top<=376-5)
        NS.SetIconHeight("loot",8); expectClearAbove(418)
        wolf(29,.72); QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        NS.SetIconHeight("loot",-8); expectClearAbove(47)
        NS.SetCategorySize("loot",nil); NS.SetIconHeight("loot",0)
    end)
    check("category editor exposes independent height slider, reset and native toggle",function()
        clickMinimap(ForeverGlimmerMinimapButton)
        local height=assert(ForeverGlimmerHeightSlider)
        local reset=assert(ForeverGlimmerHeightReset)
        local hideNative=assert(ForeverGlimmerHideNativeButton)
        local function click(button) button.scripts.OnClick(button,"LeftButton") end
        assert(not height:IsVisible() and not reset:IsVisible() and not hideNative:IsVisible())
        click(ForeverGlimmerSize_herb); assert(height:IsVisible() and hideNative:IsVisible())
        local low,high=height:GetMinMaxValues(); eq(low,-120); eq(high,120); eq(height.step,1)
        eq(height:GetValue(),0); height:SetValue(-45); eq(NS.GetIconHeight("herb"),-45)
        click(hideNative); eq(NS.ShouldHideNativeIcon("herb"),false)
        click(ForeverGlimmerSize_ore); eq(height:GetValue(),0); eq(NS.ShouldHideNativeIcon("ore"),false)
        height:SetValue(23); click(hideNative)
        eq(NS.ShouldHideNativeIcon("ore"),true); eq(NS.ShouldHideNativeIcon("herb"),false)
        click(ForeverGlimmerSize_herb); eq(height:GetValue(),-45)
        click(reset); eq(NS.GetIconHeight("herb"),0); eq(NS.GetIconHeight("ore"),23)
        eq(NS.ShouldHideNativeIcon("herb"),false); click(hideNative)
        click(ForeverGlimmerSize_ore); click(reset); click(hideNative)
        click(ForeverGlimmerSizeAll); assert(not height:IsVisible())
        ForeverGlimmerPanel:Hide()
    end)
    local function nativeFor(plate) return plate.UnitFrame.SoftTargetFrame.Icon end
    local function nativeWorldSize() return tonumber(GetCVar("SoftTargetWorldtextSize")) end
    local function expectNativeSummary(button, state)
        eq(NS.GetNativeIconSummary(),state)
        assert(button:IsVisible(),"global native icon control is hidden")
        assert(region(button,function(r)
            return r:IsVisible() and type(r.text)=="string" and r.text:match("%f[%a]"..state.."%f[%A]")
        end),"main control does not show "..state)
    end
    check("main native icon control handles mixed, all on and all off at a live ore",function()
        clickMinimap(ForeverGlimmerMinimapButton)
        local button=assert(ForeverGlimmerHideAllNativeButton)
        assert(region(button,function(r) return r:IsVisible() and r.text and r.text:find("Hide WoW icons",1,true) end))
        assert(not ForeverGlimmerHeightSlider:IsVisible())
        expectNativeSummary(button,"Mixed")
        local plate=newTarget({kind="object",id=1731})
        local native=nativeFor(plate)
        eq(native:GetAlpha(),1)
        NS.SetCategory("fish",false)
        for _,state in ipairs({"On","Off","On"}) do
            button.scripts.OnClick(button,"LeftButton")
            expectNativeSummary(button,state)
            local hide=state=="On"
            for _,category in ipairs(NS.categories) do eq(NS.ShouldHideNativeIcon(category.key),hide) end
            eq(ForeverGlimmerDB.categories.fish,false)
            eq(native:GetAlpha(),hide and 0 or 1)
            eq(nativeWorldSize(),hide and 0 or 1)
            assert(visibleArt(marker,"ore"))
        end
        newTarget(nil); NS.SetCategory("fish",true)
        for _,category in ipairs(NS.categories) do NS.SetHideNativeIcon(category.key,nil) end
        ForeverGlimmerPanel:Hide()
    end)
    check("the main summary includes disabled categories and follows individual edits",function()
        clickMinimap(ForeverGlimmerMinimapButton)
        local button=ForeverGlimmerHideAllNativeButton
        NS.SetAllHideNativeIcons(false)
        NS.SetCategory("herb",false)
        ForeverGlimmerSize_herb.scripts.OnClick(ForeverGlimmerSize_herb)
        expectNativeSummary(button,"Off")
        local single=ForeverGlimmerHideNativeButton
        single.scripts.OnClick(single,"LeftButton"); expectNativeSummary(button,"Mixed")
        for _,category in ipairs(NS.categories) do eq(NS.ShouldHideNativeIcon(category.key),category.key=="herb") end
        button.scripts.OnClick(button,"LeftButton"); expectNativeSummary(button,"On")
        single.scripts.OnClick(single,"LeftButton"); expectNativeSummary(button,"Mixed")
        for _,category in ipairs(NS.categories) do eq(NS.ShouldHideNativeIcon(category.key),category.key~="herb") end
        eq(ForeverGlimmerDB.categories.herb,false)
        for _,category in ipairs(NS.categories) do NS.SetHideNativeIcon(category.key,nil) end
        NS.SetCategory("herb",true)
        ForeverGlimmerPanel:Hide()
    end)
    check("only the selected herb loses its WoW artwork and native world text",function()
        newTarget(nil); SetCVar("SoftTargetWorldtextSize","1.5")
        local previousPlate=QA.target({kind="object",id=1731})
        local ore=nativeFor(previousPlate); ore:SetAlpha(.77)
        local herbPlate=QA.target({kind="object",id=1617,cursor="cursor_interact_32"})
        local herb=nativeFor(herbPlate); herb:SetAlpha(.65)
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED"); QA.advance(1.2)
        assert(visibleArt(marker,"herb")); assert(hasAnchor(marker,herbPlate))
        eq(herb:GetAlpha(),0); eq(herb:IsShown(),true); eq(herb:GetAtlas(),"cursor_interact_32")
        eq(NS.IsSuppressedNativeIcon(herb),true); eq(ore:GetAlpha(),.77)
        eq(nativeWorldSize(),0)
        local nextPlate=newTarget({kind="object",id=1731})
        eq(herb:GetAlpha(),.65); assert(not NS.IsSuppressedNativeIcon(herb))
        eq(nativeFor(nextPlate):GetAlpha(),1); eq(nativeWorldSize(),1.5)
        assert(visibleArt(marker,"ore")); eq(ForeverGlimmerDB.nativeWorldtextOriginal,nil)
        newTarget(nil); SetCVar("SoftTargetWorldtextSize","1")
    end)
    check("suppression follows the live classification even when the target ID stays constant",function()
        local node={kind="object",id=993333,cursor="cursor_interact_32",name="Unknown plant"}
        local plate=newTarget(node); local native=nativeFor(plate)
        assert(visibleArt(marker,"interact")); eq(native:GetAlpha(),1)
        node.lines={{type=0,leftText="Unknown plant"},{type=0,leftText="Requires Herbalism (1)"}}
        QA.advance(.6)
        assert(visibleArt(marker,"herb")); eq(native:GetAlpha(),0)
        node.quest=true; QA.fire("QUEST_LOG_UPDATE")
        assert(visibleArt(marker,"quest")); eq(native:GetAlpha(),1); eq(nativeWorldSize(),1)
        NS.SetHideNativeIcon("quest",true)
        assert(visibleArt(marker,"quest")); eq(native:GetAlpha(),0); eq(nativeWorldSize(),0)
        NS.SetHideNativeIcon("quest",false)
        eq(native:GetAlpha(),1); eq(nativeWorldSize(),1)
    end)
    check("a replacement texture on the same plate transfers suppression and original opacity",function()
        local plate=newTarget({kind="object",id=1617})
        local soft=plate.UnitFrame.SoftTargetFrame
        local first=soft.Icon; eq(first:GetAlpha(),0)
        QA.advance(1)
        local second=QA.box(soft:CreateTexture(),410,410,434,434)
        second:SetAlpha(.52); soft.Icon=second
        QA.advance(.4); eq(first:GetAlpha(),1); eq(second:GetAlpha(),0)
        eq(select(2,marker:GetPoint()),second); eq(nativeWorldSize(),0)
        newTarget(nil); eq(second:GetAlpha(),.52); eq(nativeWorldSize(),1)
    end)
    for _,unit in ipairs({"softenemy","softfriend"}) do
        check("other "..unit.." keeps its distinct native world icon",function()
            local plate=newTarget({kind="object",id=1617}); local herb=nativeFor(plate)
            QA.advance(1); eq(herb:GetAlpha(),0); eq(nativeWorldSize(),0)
            local oldExists,oldMatch=UnitExists,UnitIsUnit
            local exists,same=true,false
            UnitExists=function(u) if u==unit then return exists end; return oldExists(u) end
            UnitIsUnit=function(a,b) if a==unit and b=="softinteract" then return same end; return oldMatch(a,b) end
            local setting=unit=="softenemy" and "softtargeticonenemy" or "softtargeticonfriend"
            QA.cv[setting]="1"; QA.advance(.4)
            eq(herb:GetAlpha(),0); eq(nativeWorldSize(),1)
            exists=false; QA.advance(.4); eq(nativeWorldSize(),0)
            exists=true; same=true; QA.advance(.4); eq(nativeWorldSize(),0)
            same={_mockSecret=true}; QA.advance(.4); eq(nativeWorldSize(),1)
            QA.cv[setting]="0"; QA.advance(.4); eq(nativeWorldSize(),0)
            eq(herb:GetAlpha(),0)
            same=false; QA.cv[setting]="1"; QA.advance(.4); eq(nativeWorldSize(),1)
            SetCVar("SoftTargetWorldtextSize","1.25")
            exists=false; QA.advance(.4); eq(nativeWorldSize(),1.25)
            UnitExists,UnitIsUnit=oldExists,oldMatch; QA.cv[setting]=nil
            newTarget(nil); eq(nativeWorldSize(),1.25); SetCVar("SoftTargetWorldtextSize","1")
        end)
    end
    check("category disable, master disable, and unanchored herb keep WoW artwork available",function()
        local plate=newTarget({kind="object",id=1617}); local native=nativeFor(plate)
        eq(native:GetAlpha(),0)
        NS.SetCategory("herb",false); eq(native:GetAlpha(),1); eq(nativeWorldSize(),1)
        assert(not marker:IsVisible())
        NS.SetCategory("herb",true); eq(native:GetAlpha(),0)
        NS.SetEnabled(false); eq(native:GetAlpha(),1); eq(nativeWorldSize(),1)
        NS.SetEnabled(true); eq(native:GetAlpha(),0)
        newTarget({kind="object",id=1617,plate=false})
        assert(visibleArt(marker,"herb")); eq(select(2,marker:GetPoint()),UIParent)
        eq(native:GetAlpha(),1); eq(nativeWorldSize(),1)
        local forbidden=QA.target({kind="object",id=1617}); forbidden.forbidden=true
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED"); eq(nativeFor(forbidden):GetAlpha(),1)
        eq(nativeWorldSize(),1)
    end)
    check("plate removal and a hidden anchor restore both forms of WoW artwork",function()
        local plate=newTarget({kind="object",id=1617}); local native=nativeFor(plate)
        QA.fire("NAME_PLATE_UNIT_REMOVED","nameplate5")
        eq(native:GetAlpha(),1); eq(nativeWorldSize(),1); assert(not marker:IsVisible())
        QA.target(nil); QA.advance(.2)
        plate=newTarget({kind="object",id=1617}); native=nativeFor(plate)
        QA.advance(1.2); plate:Hide(); QA.advance(.4)
        eq(native:GetAlpha(),1); eq(nativeWorldSize(),1)
        assert(visibleArt(marker,"herb")); eq(select(2,marker:GetPoint()),UIParent)
        newTarget(nil)
    end)
    check("hidden root UI releases the native icon while the world plate stays visible",function()
        local plate=newTarget({kind="object",id=1617}); local native=nativeFor(plate)
        plate:SetParent(nil)
        QA.advance(1.2); eq(native:GetAlpha(),0); eq(nativeWorldSize(),0)
        UIParent:Hide(); QA.advance(.4)
        assert(plate:IsVisible() and not marker:IsVisible())
        eq(native:GetAlpha(),1); eq(nativeWorldSize(),1)
        UIParent:Show(); QA.advance(.4)
        assert(visibleArt(marker,"herb")); eq(native:GetAlpha(),0); eq(nativeWorldSize(),0)
        newTarget(nil)
    end)
    check("forbidden or third-party-owned native artwork remains untouched",function()
        local p=QA.target({kind="object",id=1617}); local n=nativeFor(p)
        n.forbidden=true; n:SetAlpha(.8); local touched=false
        n.SetAlpha=function() touched=true; error("forbidden native icon write") end
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED"); QA.advance(.5); eq(touched,false)
        assert(visibleArt(marker,"herb")); newTarget(nil); eq(touched,false)
        p=newTarget({kind="object",id=1617}); n=nativeFor(p); eq(n:GetAlpha(),0)
        n:SetAlpha(.45); SetCVar("SoftTargetWorldtextSize",".75")
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED"); QA.advance(1.2)
        eq(n:GetAlpha(),.45); eq(nativeWorldSize(),.75)
        newTarget(nil); eq(n:GetAlpha(),.45); eq(nativeWorldSize(),.75)
        SetCVar("SoftTargetWorldtextSize","1")
    end)
    check("combat and world transitions release or recover previous native settings",function()
        local p=newTarget({kind="object",id=1617}); local n=nativeFor(p)
        eq(n:GetAlpha(),0); eq(nativeWorldSize(),0)
        local writes=#QA.writes
        QA.setCombat(true); QA.fire("PLAYER_REGEN_DISABLED"); QA.advance(.3)
        assert(not marker:IsVisible()); eq(#QA.writes,writes)
        QA.target({kind="object",id=1731})
        QA.setCombat(false); QA.fire("PLAYER_REGEN_ENABLED")
        eq(n:GetAlpha(),1); eq(nativeWorldSize(),1); assert(visibleArt(marker,"ore"))
        p=newTarget({kind="object",id=1617}); n=nativeFor(p)
        QA.fire("PLAYER_LEAVING_WORLD"); eq(n:GetAlpha(),1); eq(nativeWorldSize(),1)
        QA.fire("PLAYER_ENTERING_WORLD"); eq(n:GetAlpha(),0)
    end)
    for _,case in ipairs({
        {label="explicitly writable",known=true,worldSafe=true,textureSafe=true},
        {label="locked",known=true,locked=true,textureSafe=true},
        {label="secure",known=true,secure=true,protect="plate"},
        {label="read-only",known=true,readonly=true,protect="icon"},
        {label="insufficient metadata",incomplete=true},
        {label="no metadata API",protect="unit"},
        {label="writable with protected parent",known=true,worldSafe=true,protect="soft"},
    }) do
        check("native artwork recovery during combat with "..case.label,function()
            newTarget(nil); SetCVar("SoftTargetWorldtextSize","1.3")
            local plate=newTarget({kind="object",id=1617}); local icon=nativeFor(plate)
            local soft=icon:GetParent()
            local regions={plate=plate,unit=plate.UnitFrame,soft=soft,icon=icon}
            for name,r in pairs(regions) do
                if case.known or case.protect then
                    local protected=case.protect==name
                    r.IsProtected=function() return protected end
                end
            end
            local oldInfo=C_CVar.GetCVarInfo
            if case.known or case.incomplete then
                C_CVar.GetCVarInfo=function(name)
                    if name:lower()~="softtargetworldtextsize" then return end
                    if case.incomplete then return GetCVar(name),"1",false,false end
                    return GetCVar(name),"1",false,false,case.locked==true,case.secure==true,case.readonly==true
                end
            end
            assert(icon:GetAlpha()==0 and nativeWorldSize()==0)
            local blocked=QA.blockedWrites
            QA.combatWritableWorldtext=case.worldSafe
            QA.setCombat(true); QA.fire("PLAYER_REGEN_DISABLED")
            eq(QA.blockedWrites,blocked)
            eq(icon:GetAlpha(),case.textureSafe and 1 or 0)
            if case.worldSafe then
                eq(nativeWorldSize(),1.3); eq(ForeverGlimmerDB.nativeWorldtextOriginal,nil)
                -- A player changes the restored value before leaving combat.
                SetCVar("SoftTargetWorldtextSize","1.7")
            else
                eq(nativeWorldSize(),0); eq(ForeverGlimmerDB.nativeWorldtextOriginal,"1.3")
            end
            QA.target(nil); QA.setCombat(false)
            QA.fire("PLAYER_REGEN_ENABLED"); QA.advance(.4)
            eq(icon:GetAlpha(),1); eq(nativeWorldSize(),case.worldSafe and 1.7 or 1.3)
            eq(ForeverGlimmerDB.nativeWorldtextOriginal,nil)
            C_CVar.GetCVarInfo=oldInfo; QA.combatWritableWorldtext=nil
            SetCVar("SoftTargetWorldtextSize","1")
        end)
    end
    check("logout restores settings",function()
        local p=newTarget({kind="object",id=1617}); local native=nativeFor(p)
        QA.fire("PLAYER_LOGOUT")
        eq(native:GetAlpha(),1); eq(nativeWorldSize(),1)
        eq(ForeverGlimmerDB.nativeWorldtextOriginal,nil)
        for key,val in pairs(initial) do eq(GetCVar(key),val) end
    end)
end
qaPassed=passed
