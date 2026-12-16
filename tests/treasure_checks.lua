-- Test the interaction path with only one source of identity at a time.
local passed = 0
local function expect(expected, id, name, options)
    local obj = options or {}
    obj.kind, obj.plate, obj.id, obj.name = "object", false, id, name
    QA.target(obj)
    local actual = NS.Detect(true)
    assert(actual == expected, ("%s (%s) got %s, wanted %s"):format(
        tostring(name), tostring(id), tostring(actual), expected))
    passed = passed + 1
end

QA.fire("ADDON_LOADED", "ForeverGlimmer")
QA.fire("PLAYER_LOGIN")
local unknown = 9999999
local hand = "cursor_interact_32"
-- Independent examples from Forever, Classic, SoD, expansions and Retail.
local examples = {
    {626718, "Dented Chest"}, {626752, "Dented Chest"}, {181238, "Dented Chest"},
    {2843, "Battered Chest"}, {2845, "Tattered Chest"}, {2855, "Solid Chest"},
    {2851, "Iron Bound Chest"}, {4148, "Mithril Bound Chest"},
    {74447, "Large Iron Bound Chest"}, {75297, "Large Iron Bound Chest"},
    {75298, "Large Solid Chest"}, {153462, "Large Solid Chest"},
    {131979, "Large Darkwood Chest"}, {153465, "Large Mithril Bound Chest"},
    {160845, "Dark Coffer"}, {179492, "Dented Footlocker"},
    {179697, "Arena Treasure Chest"}, {184930, "Solid Fel Iron Chest"},
    {184936, "Bound Adamantite Chest"}, {207471, "Runestone Treasure Chest"},
    {220994, "Timeless Chest"}, {221670, "Moss-Covered Chest"},
    {243860, "Gleaming Draenic Chest"}, {279260, '"Cleverly" Disguised Chest'},
    {376426, "Magic-Bound Chest"}, {413590, "Bountiful Coffer"},
    {433596, "Spellbound War Chest"}, {454321, "Thimble's Cache"},
    {629472, "Admiral's Treasure Chest"},
    {645208, "Sunken Diver's Chest"}, {676819, "Abyssal Chest"},
    {696117, "Adequate Treasure Chest"},
}
for _, example in ipairs(examples) do
    expect("treasure", example[1], nil, {cursor=hand})
    expect("treasure", unknown, example[2], {cursor=hand})
end

expect("treasure", unknown, "  |cffffffffLARGE   Iron Bound Chest|r  ")
expect("treasure", unknown, "Admiral’s Treasure Chest")
expect("treasure", unknown, nil, {lines={{type=0, leftText="Moss-Covered Chest"}}})
expect("treasure", 442728, "Chest")
expect("treasure", 437751, "Strongbox")
expect("treasure", 235869, "Weapons Cache")
expect("interact", 461492, "Weapons Cache")
expect("treasure", 232311, "Saberon Stash")
expect("interact", 234474, "Saberon Stash")
expect("treasure", 281376, "Freya's Gift")
expect("interact", 307330, "Captain's Footlocker")
expect("treasure", unknown, "Heirloom Coffer")
expect("interact", 33, "Locked Chest")
expect("interact", 2734, "Waterlogged Chest")
expect("interact", 124072, "Duskwood Chest")
expect("interact", 130126, "Gallywix's Lockbox")
expect("interact", 185297, "Lianthe's Strongbox")
expect("interact", 174565, "Dark Coffer")
expect("interact", 457387, "Dwarven Heirloom")
expect("interact", 694934, "Fallen Log")
expect("interact", 178084, "Felix's Chest")
expect("interact", 178244, "Practice Lockbox")
expect("interact", unknown, nil, {cursor="cursor_loot_32"})
expect("interact", unknown, nil, {lines={{type=0,leftText="Notice"},{type=0,leftText="Solid Chest"}}})
expect("interact", unknown, nil, {lines={{type=Enum.TooltipDataLineType.QuestTitle,leftText="Solid Chest"}}})
for _, caption in ipairs({"Chest", "Strongbox", "Chestnut Tree", "Dented Chest Key",
        "Dead Man's Chestplate", "Chest of Drawers", "Domination Chest Seal",
        "Guild Bank", "Test Chest", "Dark Coffer Door", "Empty Chest", "Practice Lockbox"}) do
    expect("interact", unknown, caption)
end

-- Native quest and profession signals still win when a caption is ambiguous.
expect("quest", 74447, "Large Iron Bound Chest", {quest=true})
expect("quest", 2850, "Solid Chest", {cursor="cursor_questinteract_32"})
expect("quest", 33, "Locked Chest", {quest=true})
expect("herb", 1617, "Solid Chest")
expect("ore", 1731, "Solid Chest")
expect("fish", 35591, "Battered Chest")
expect("herb", unknown, "Dented Chest", {cursor="cursor_gatherherbs_32"})
expect("ore", unknown, "Dented Chest", {cursor="cursor_mine_32"})
expect("mail", unknown, "Dented Chest", {cursor="cursor_mail_32"})

-- A missing GUID must not prevent matching a clear name.
local original = UnitGUID
UnitGUID = function() return nil end
expect("treasure", nil, "Solid Chest")
expect("interact", nil, "Chest")
UnitGUID = original

local ids, names, excluded = 0, 0, 0
for id, match in pairs(NS.TreasureIDs) do
    if match then
        expect("treasure", id, nil)
        ids = ids + 1
    else
        expect("interact", id, "Solid Chest")
        excluded = excluded + 1
    end
end
for key in pairs(NS.TreasureNames) do
    expect("treasure", unknown, key)
    names = names + 1
end
return passed, ids, names, excluded
