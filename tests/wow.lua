-- Stand-ins for the documented 1.60.1 UI, units, events and CVar surface.
-- All game interactions are simulated; no writes occur to the actual client.
local frames, timers, writes, chats = {}, {}, {}, {}
local now, inCombat = 0, false
local world = {}
local cv = { softtargetinteract = "0", softtargeticongameobject = "0",
    softtargetnameplateinteract = "0", softtargetinteractrange = "10",
    nameplategameobjectmaxdistance = "12", softtargetinteractonlyinrange = "1",
    softtargetinteractarc = "1", softtargetinteractrangeishard = "1",
    softtargetworldtextsize = "1" }
QA = { frames=frames, cv=cv, writes=writes, chats=chats, limits={}, readOnly={}, blockedWrites=0 }
local function noop() end
local methods = {}
local function widget(kind, name, parent)
    local w = setmetatable({ kind=kind, name=name, parent=parent, children={},
        scripts={}, events={}, points={}, shown=true, alpha=1, strata="MEDIUM" },
        { __index=methods })
    if name then _G[name] = w end
    if parent then table.insert(parent.children,w) end
    return w
end
function CreateFrame(kind,name,parent,template)
    local w=widget(kind,name,parent); table.insert(frames,w); return w
end
function methods:CreateTexture(name) return widget("Texture",name,self) end
function methods:CreateFontString(name) return widget("FontString",name,self) end
function methods:SetScript(event,cb) self.scripts[event]=cb end
function methods:GetScript(event) return self.scripts[event] end
function methods:HookScript(event,cb)
    local old=self.scripts[event]
    self.scripts[event]=function(...) if old then old(...) end; cb(...) end
end
function methods:RegisterEvent(name) self.events[name]=true end
function methods:UnregisterEvent(name) self.events[name]=nil end
function methods:UnregisterAllEvents() self.events={} end
function methods:IsEventRegistered(name) return self.events[name] == true end
function methods:Show()
    local change=not self.shown; self.shown=true
    if change and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function methods:Hide()
    local change=self.shown; self.shown=false
    if change and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:SetShown(on) if on then self:Show() else self:Hide() end end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function methods:IsForbidden() return self.forbidden or false end
function methods:GetRect()
    if self.geometryError then error("unavailable region bounds") end
    if self.rect then return unpack(self.rect) end
end
function methods:GetLeft() local x=self:GetRect(); return x end
function methods:GetRight() local x,_,w=self:GetRect(); return x and x+w end
function methods:GetBottom() local _,y=self:GetRect(); return y end
function methods:GetTop() local _,y,_,h=self:GetRect(); return y and y+h end
function methods:GetCenter()
    local x,y,w,h=self:GetRect()
    if x then return x+w*.5,y+h*.5 end
end
function methods:GetEffectiveScale()
    return self.effectiveScale or (self.parent and self.parent:GetEffectiveScale()) or 1
end
function methods:GetEffectiveAlpha()
    return self.alpha * (self.parent and self.parent:GetEffectiveAlpha() or 1)
end
function methods:GetName() return self.name end
function methods:GetParent() return self.parent end
function methods:SetParent(p) self.parent=p end
function methods:SetPoint(...) table.insert(self.points,{...}) end
function methods:GetPoint(n) local a=self.points[n or 1]; if a then return unpack(a) end end
function methods:ClearAllPoints() self.points={} end
function methods:SetSize(w,h)
    local changed=self.w~=w or self.h~=h
    self.w=w; self.h=h
    if changed and self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self,w,h) end
end
function methods:SetWidth(w) self.w=w end
function methods:SetHeight(h) self.h=h end
function methods:GetWidth() return self.w end
function methods:GetHeight() return self.h end
function methods:GetStringWidth() return self.w end
function methods:GetStringHeight() return self.h end
function methods:SetAlpha(a) self.alpha=a end
function methods:GetAlpha() return self.alpha end
function methods:SetTexture(t) self.texture=t; self.atlas=nil end
function methods:GetTexture() return self.texture end
function methods:GetTextureFileID() return type(self.texture)=="number" and self.texture or nil end
function methods:SetAtlas(a) self.atlas=a; self.texture=nil end
function methods:GetAtlas() return self.atlas end
function methods:SetText(s) self.text=s end
function methods:GetText() return self.text end
function methods:SetChecked(v) self.checked=v end
function methods:GetChecked() return self.checked end
function methods:SetFrameStrata(s) self.strata=s end
function methods:GetFrameStrata() return self.strata end
function methods:SetFrameLevel(l) self.level=l end
function methods:GetFrameLevel() return self.level or 1 end
function methods:SetValue(v)
    if self.minValue then v=math.max(self.minValue,math.min(self.maxValue,v)) end
    if self.value==v then return end
    self.value=v
    if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,v,false) end
end
function methods:SetMinMaxValues(low,high) self.minValue=low; self.maxValue=high end
function methods:GetMinMaxValues() return self.minValue,self.maxValue end
function methods:SetValueStep(step) self.step=step end
function methods:GetValue() return self.value end
function methods:GetUnit() return self.unitToken end
function methods:Enable() self.disabled=false end
function methods:Disable() self.disabled=true end
function methods:SetEnabled(enabled) self.disabled=not enabled end
function methods:IsEnabled() return not self.disabled end
for _,key in ipairs({"SetAllPoints","EnableMouse","SetMovable","RegisterForDrag","SetClampedToScreen",
    "SetBackdrop","SetBackdropColor","SetBackdropBorderColor","SetColorTexture","SetVertexColor",
    "SetBlendMode","SetTexCoord","SetDrawLayer","SetFont","SetFontObject","SetTextColor","SetShadowColor",
    "SetShadowOffset","SetJustifyH","SetJustifyV","SetNormalFontObject","SetHighlightFontObject",
    "SetHighlightTexture","SetPushedTexture","SetNormalTexture","SetCheckedTexture","RegisterForClicks",
    "SetObeyStepOnDrag","SetOrientation","SetThumbTexture",
    "SetHitRectInsets","SetMouseClickEnabled","SetMouseMotionEnabled","SetToplevel","SetScale",
    "StartMoving","StopMovingOrSizing","SetWordWrap",
    "SetPropagateMouseClicks","SetPropagateMouseMotion","SetUserPlaced","SetClipsChildren"}) do
    methods[key]=noop
end
UIParent=widget("Frame","UIParent"); UIParent:SetSize(1920,1080)
UIParent.rect={0,0,1920,1080}
Minimap=widget("Frame","Minimap",UIParent)
Minimap:SetSize(160,160); Minimap.rect={1500,650,160,160}
QA.mapShape="ROUND"
function GetMinimapShape() return QA.mapShape end
function GetCursorPosition() return QA.cursorX or 0, QA.cursorY or 0 end
GameTooltip=widget("GameTooltip","GameTooltip",UIParent); GameTooltip:Hide()
function methods:SetOwner(owner) self.owner=owner; self.lines={} end
function methods:GetOwner() return self.owner end
function methods:IsOwned(owner) return self.owner==owner end
function methods:AddLine(text) table.insert(self.lines,text) end
SettingsPanel=widget("Frame","SettingsPanel",UIParent); SettingsPanel:Hide()
function HideUIPanel(panel) panel:Hide() end
Settings={}
QA.settings={}
function Settings.RegisterCanvasLayoutCategory(canvas,name)
    local category={canvas=canvas,name=name,GetID=function(self) return self.name end}
    return category,{}
end
function Settings.RegisterAddOnCategory(category) table.insert(QA.settings,category) end
DEFAULT_CHAT_FRAME={AddMessage=function(_,s) table.insert(chats,s) end}
function print(...) table.insert(chats,table.concat({...}," ")) end
UISpecialFrames={}; SlashCmdList={}
function GetTime() return now end
function InCombatLockdown() return inCombat end
function UnitAffectingCombat() return inCombat end
function QA.setCombat(v) inCombat=v end
function GetLocale() return "enUS" end
function HasNewMail() return QA.newMail end
function IsLoggedIn() return true end
C_CVar={}
function C_CVar.GetCVar(k) return cv[k:lower()] end
function C_CVar.SetCVar(k,v)
    local key=k:lower()
    if inCombat and not (QA.combatWritableWorldtext and key=="softtargetworldtextsize")
        and not (QA.combatWritablePlate and key=="softtargetnameplateinteract") then
        QA.blockedWrites=QA.blockedWrites+1
        error("CVar write during combat")
    end
    table.insert(writes,{k,tostring(v)})
    if cv[key]==nil or QA.readOnly[key] then return false end
    if QA.limits[key] then v=math.min(tonumber(v),QA.limits[key]) end
    cv[key]=tostring(v)
    return true
end
GetCVar=C_CVar.GetCVar; SetCVar=C_CVar.SetCVar
C_Timer={After=function(delay,cb) table.insert(timers,{time=now+delay,callback=cb}) end}
function QA.fire(name,...)
    for _,f in ipairs(frames) do
        if f.events[name] and f.scripts.OnEvent then f.scripts.OnEvent(f,name,...) end
    end
end
function QA.advance(n)
    for i=1,math.ceil(n/0.05) do
        now=now+0.05
        for t=#timers,1,-1 do
            local timer=timers[t]
            if timer.time<=now then table.remove(timers,t); timer.callback() end
        end
        for _,f in ipairs(frames) do
            if f.shown and f.scripts.OnUpdate then f.scripts.OnUpdate(f,0.05) end
        end
    end
end
function QA.target(opts)
    world=opts or {}
    if not opts then return end
    if world.plate~=false then
        local plate=widget("Frame",nil,UIParent); plate.unitToken="nameplate5"
        local uf=widget("Frame",nil,plate); uf.unit="nameplate5"
        local soft=widget("Frame",nil,uf); local icon=soft:CreateTexture()
        icon:SetAtlas(world.cursor); soft.Icon=icon; uf.SoftTargetFrame=soft
        QA.box(plate,300,380,500,405); QA.box(uf,300,380,500,405)
        QA.box(icon,388,404,412,428)
        plate.UnitFrame=uf; world.livePlate=plate
    end
    return world.livePlate
end
-- Store the layout in the region's coordinate space. Callers specify physical
-- edges so a mixed-scale nameplate and the root-UI marker can be compared.
function QA.box(widget,left,bottom,right,top,scale)
    if scale then widget.effectiveScale=scale end
    local s=widget:GetEffectiveScale()
    widget.rect={left/s,bottom/s,(right-left)/s,(top-bottom)/s}
    widget:SetSize(widget.rect[3],widget.rect[4])
    return widget
end
local function same(u) return (u=="softinteract" or (u=="nameplate5" and world.livePlate)) and world.kind~=nil end
function UnitExists(u) return same(u) and true or false end
function UnitIsUnit(a,b) return same(a) and same(b) and true or false end
function UnitIsGameObject(u) return same(u) and world.kind=="object" end
function UnitGUID(u)
    if same(u) then return (world.kind=="object" and "GameObject" or world.kind=="player" and "Player" or "Creature").."-0-1-99-123-"..tostring(world.id or 333).."-001" end
end
function UnitName(u) if same(u) then return world.name end end
function UnitIsPlayer(u) return same(u) and world.kind=="player" end
function UnitIsDead(u) return same(u) and world.dead==true end
UnitIsDeadOrGhost=UnitIsDead
function CanLootUnit(guid)
    local loot=guid==UnitGUID("softinteract") and world.lootable==true
    return loot,loot
end
function UnitCanBeLooted(u) return same(u) and world.lootable==true end
C_QuestLog={UnitIsRelatedToActiveQuest=function(u) return same(u) and world.quest or false end}
C_TooltipInfo={GetUnit=function(u) if same(u) then return {lines=world.lines or {}} end end}
C_NamePlate={GetNamePlateForUnit=function(u) if same(u) then return world.livePlate end end,
    GetNamePlates=function() return world.livePlate and {world.livePlate} or {} end}
function SetUnitCursorTexture(t,u)
    t:SetTexture(nil)
    if same(u) and world.cursor then t:SetAtlas(world.cursor); return true end
    return false
end
function GetFileIDFromPath() end
C_Texture={GetAtlasInfo=function() end}
function issecretvalue(v) return type(v)=="table" and v._mockSecret==true end
Enum={SoftTargetEnableFlags={Any=3},TooltipDataLineType={None=0,QuestObjective=8,QuestTitle=17},
    TooltipDataType={Object=4,Unit=2,Item=0}}
function QA.command(arg)
    for key,cb in pairs(SlashCmdList) do
        if _G["SLASH_"..key.."1"]=="/fglow" then return cb(arg) end
    end
    error("No slash handler for /fglow")
end
