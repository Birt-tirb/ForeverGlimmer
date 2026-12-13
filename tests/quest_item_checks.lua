-- A journal may still be active after one of several pickups is complete.
local q, lt = QA.quest, Enum.TooltipDataLineType
local ledger = {type="item", text="1/1 Sealed Ledger", finished=true}
local key = {type="object", text="Vault Key: 0/1", finished=false}
local entry = {questID=91001, title="Recover the records", objectives={ledger,key}}
local other = {questID=91002, title="Another copy", objectives={
    {type="item", text="0/1 Sealed Ledger", finished=false}}}
q.setJournal({entry})
QA.fire("ADDON_LOADED","ForeverGlimmer")
QA.fire("PLAYER_LOGIN")
QA.fire("PLAYER_ENTERING_WORLD")
local object = q.add("nameplate1",92001,"Sealed Ledger")
object.guid = "GameObject-0-1-99-123-92001-01"
object.object, object.attackable, object.related = true, false, true
q.interact = object
local function row(name, right)
    return {type=lt.QuestObjective, leftText=name, rightText=right}
end
local function title(quest)
    return {type=lt.QuestTitle, id=quest.questID, leftText=quest.title}
end

local count = 0
local function expect(message, kind, caption, ...)
    object.name = caption
    object.plate.UnitFrame.name:SetText(caption)
    object.lines = {{type=0,leftText=caption}, ...}
    QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
    QA.advance(.3)
    assert(NS.Detect() == kind, message)
    assert(ForeverGlimmerMarker:IsVisible() and
        ForeverGlimmerMarker.children[1]:GetTexture() == NS.IconPath(kind), message.." (marker)")
    count = count + 1
end
expect("completed objective overrides a native quest flag", "interact", "Sealed Ledger")
expect("text-only progress cannot revive a completed pickup", "interact", "Sealed Ledger",
    title(entry), row("1/1 Sealed Ledger"))
expect("a different container caption still honours the journal", "interact", "Strongbox",
    title(entry), row("0/1 Sealed Ledger"))
expect("another objective in the same quest is still needed", "quest", "Strongbox",
    title(entry), row("1/1 Sealed Ledger"), row("0/1 Vault Key"))
expect("a live count can finish before the journal", "interact", "Vault Key",
    title(entry), row("- Vault Key: 1/1"))
expect("a split count can finish before the journal", "interact", "Vault Key",
    title(entry), row("Vault Key","1/1"))
expect("the tooltip did not mutate journal state", "quest", "Vault Key")
expect("an unmatched text-only count is still terminal", "interact", "Strongbox",
    title(entry), row("1/1 Uncached item"))
expect("native incomplete rows still work without a matching journal caption", "quest", "Strongbox",
    title(entry), row("Uncached item: 1/2"))

q.setJournal({other, entry})
QA.fire("QUEST_LOG_UPDATE")
QA.advance(.5)
expect("one finished quest cannot suppress another needing the same item", "quest", "Sealed Ledger",
    title(entry), row("1/1 Sealed Ledger"))
expect("a container belonging only to the finished objective stays unmarked", "interact", "Strongbox",
    title(entry), row("0/1 Sealed Ledger"))
expect("the same name in another quest can mark its own container", "quest", "Strongbox",
    title(other), row("0/1 Sealed Ledger"))
expect("both copies complete at different times", "interact", "Sealed Ledger",
    title(entry), row("0/1 Sealed Ledger"), title(other), row("1/1 Sealed Ledger"))
local lamp = {questID=91003, title="Read by lamplight", objectives={
    {type="event", text="0/1 Lamp lit", finished=false}}}
q.setJournal({entry, lamp})
QA.fire("QUEST_LOG_UPDATE")
QA.advance(.5)
expect("a finished pickup can still be used by a different quest", "quest", "Sealed Ledger",
    title(entry), row("1/1 Sealed Ledger"), title(lamp), row("0/1 Lamp lit"))
other.isHidden = true
q.setJournal({other})
QA.fire("QUEST_LOG_UPDATE")
QA.advance(.5)
expect("a hidden quest does not mark a pickup through a tooltip", "interact", "Sealed Ledger",
    title(other), row("0/1 Sealed Ledger"))
return count
