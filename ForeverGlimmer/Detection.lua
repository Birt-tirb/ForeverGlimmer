local _, ns = ...
local target = "softinteract"

-- IDs identify object templates, independent of the player's language.
local objectKinds = {
    [35591] = "fish", -- Fishing Bobber
    [180682] = "fish", [180683] = "fish", -- Oily Blackmouth and Firefin Snapper schools
}

-- Forever uses distinct mailbox templates even within the same city.
-- https://db.icy-veins.com/wow-forever/objects/mailbox/
for _, id in ipairs({
    32349, 142075, 142089, 142093, 142094, 142095, 142102, 142103, 142109, 142110,
    142111, 142117, 142119, 143981, 143982, 143983, 143984, 143985, 143986, 143987,
    143988, 143989, 143990, 144011, 144112, 144125, 144128, 144129, 144130, 144131,
    144179, 153578, 153716, 157637, 163313, 163645, 164618, 164840, 171556, 171699,
    171752, 173047, 173221, 176319, 176324, 176404, 177044, 178864, 179895, 179896,
    180451, 181236, 181639, 556646, 556693, 560880, 560881, 560883, 560884, 560885,
    560886, 560887, 560888, 560901, 561073, 561074, 561075, 602722, 642744, 642745,
    644436, 644437, 644438, 644439, 644440, 644441, 644488, 650428, 650577, 650593,
    650666, 651604, 652323, 652324, 655669, 656700, 656748, 657031, 658827, 658919,
    658920, 658921, 658922, 658923, 658924, 658925, 658926, 658927, 658970, 659159,
    659816, 659829, 659837, 696264, 696265, 696266, 696267, 696268, 696269, 696270,
    696271, 696272, 696273, 696274, 696275, 696276, 696277, 696278, 696279, 696280,
    696281, 696374, 696434, 696607, 696751, 703257, 703896,
}) do
    objectKinds[id] = "mail"
end

-- Object template IDs identify gathering nodes across client languages. In
-- Forever even a starting area can use several IDs for the same herb.
local herbNames = {
    [1617]="Silverleaf", [1618]="Peacebloom", [1619]="Earthroot",
    [3724]="Peacebloom", [3725]="Silverleaf", [3726]="Earthroot",
    [3727]="Mageroyal", [3729]="Briarthorn", [3730]="Bruiseweed",
    [656160]="Wilted Peacebloom", [656161]="Stunted Silverleaf",
    [657454]="Wilted Peacebloom", [657455]="Stunted Silverleaf",
    [657380]="Silverleaf", [657382]="Peacebloom", [657458]="Earthroot",
    [1620]="Mageroyal", [1621]="Briarthorn", [1622]="Bruiseweed", [1623]="Wild Steelbloom",
    [1624]="Kingsblood", [1628]="Grave Moss", [2041]="Liferoot", [2042]="Fadeleaf",
    [2043]="Khadgar's Whisker", [2044]="Wintersbite", [2045]="Stranglekelp",
    [2046]="Goldthorn", [2866]="Firebloom", [142140]="Purple Lotus", [142141]="Arthas' Tears",
    [142142]="Sungrass", [142143]="Blindweed", [142144]="Ghost Mushroom", [142145]="Gromsblood",
    [176583]="Golden Sansam", [176584]="Dreamfoil", [176586]="Mountain Silversage",
    [176587]="Plaguebloom", [176588]="Icecap", [176589]="Black Lotus",
}

local oreNames = {
    [1731]="Copper Vein", [1732]="Tin Vein", [1733]="Silver Vein", [1734]="Gold Vein",
    [1735]="Iron Deposit", [2040]="Mithril Deposit", [2047]="Truesilver Deposit",
    [324]="Small Thorium Vein", [175404]="Rich Thorium Vein", [165658]="Dark Iron Deposit",
    [562111]="Poor Copper Vein", [656332]="Chunk of Amber", [656333]="Large Chunk of Amber",
    [1610]="Incendicite Mineral Vein", [2653]="Lesser Bloodstone Deposit",
    [19903]="Indurium Mineral Vein", [73940]="Ooze Covered Silver Vein",
    [73941]="Ooze Covered Gold Vein", [123310]="Ooze Covered Mithril Deposit",
    [123309]="Ooze Covered Truesilver Deposit", [123848]="Ooze Covered Thorium Vein",
    [177388]="Ooze Covered Rich Thorium Vein", [180215]="Hakkari Thorium Vein",
}

local cursorKinds = {
    GatherHerbs = "herb", Herb = "herb", Mine = "ore", Mining = "ore",
    QuestInteract = "quest", Mail = "mail",
    -- Mark ordinary cursor aliases explicitly so their file IDs cannot be
    -- mistaken for a gathering cursor if a client uses shared atlas artwork.
    Interact = false, OpenHand = false, Point = false, Pickup = false,
    Loot = false, LootAll = false, Skin = false,
}
-- Exact English display names cover variants of these templates. Other
-- locales still use template IDs, cursor artwork and the game's quest data.
local namedKinds = {
    ["Fishing Bobber"] = "fish",
    ["Mailbox"] = "mail",
}
local cursorKeys = {}
local probe

for id, name in pairs(herbNames) do
    objectKinds[id] = "herb"
    namedKinds[name] = "herb"
end
for id, name in pairs(oreNames) do
    objectKinds[id] = "ore"
    namedKinds[name] = "ore"
end

local function public(value)
    if issecretvalue and issecretvalue(value) then return nil end
    if type(value) == "table" and issecrettable and issecrettable(value) then return nil end
    return value
end

-- Feature-detect reads that can be missing or restricted. Never compare a
-- secret value, including booleans, or use it as a table key.
local function read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value, second = pcall(fn, ...)
    if ok then return public(value), public(second) end
end

local function recordCursorFile(file, kind)
    if type(file) ~= "number" or file <= 0 then return end
    local prior = cursorKeys[file]
    if prior == nil or prior == kind then cursorKeys[file] = kind else cursorKeys[file] = false end
end

for name, kind in pairs(cursorKinds) do
    for _, prefix in ipairs({ "", "Unable" }) do
        local key = prefix .. name
        cursorKeys[key:lower()] = kind
        local fileID = read(GetFileIDFromPath, "Interface\\Cursor\\" .. key .. ".blp")
        recordCursorFile(fileID, kind)
        for _, atlasPrefix in ipairs({ "cursor_", "crosshair_" }) do
            local info = C_Texture and read(C_Texture.GetAtlasInfo, atlasPrefix .. key:lower() .. "_32")
            if info then
                -- A subrectangle in a packed atlas is not a unique cursor.
                local l, r = public(info.leftTexCoord), public(info.rightTexCoord)
                local t, b = public(info.topTexCoord), public(info.bottomTexCoord)
                local standalone = (l == nil and r == nil and t == nil and b == nil)
                    or (l == 0 and r == 1 and t == 0 and b == 1)
                recordCursorFile(public(info.file), standalone and kind or false)
            end
        end
    end
end

local english = GetLocale and (GetLocale() == "enUS" or GetLocale() == "enGB")

local function plainText(text)
    if type(text) ~= "string" then return nil end
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^%s*(.-)%s*$"))
end

local professionLines, requirementPatterns = {}, {}
local function registerProfession(skillLine, englishName, kind)
    local name = C_TradeSkillUI and read(C_TradeSkillUI.GetTradeSkillDisplayName, skillLine)
    if (type(name) ~= "string" or name == "") and C_TradeSkillUI then
        local info = read(C_TradeSkillUI.GetProfessionInfoBySkillLineID, skillLine)
        name = info and public(info.professionName)
    end
    if type(name) ~= "string" or name == "" then name = english and englishName end
    if type(name) ~= "string" or name == "" then return end
    professionLines[name] = kind
    -- Format the native localized string with a sentinel rank, then allow any
    -- numeric rank in that position. Match the complete line, never prose.
    local formatString = ITEM_MIN_SKILL or (english and "Requires %s (%d)")
    if type(formatString) == "string" then
        local ok, sample = pcall(string.format, formatString, name, 9876)
        if ok and sample:find("9876", 1, true) then
            local pattern = sample:gsub("([^%w ])", "%%%1"):gsub("9876", "%%d+")
            requirementPatterns["^" .. pattern .. "$"] = kind
        end
    end
    if english then professionLines["Requires " .. name] = kind end
    local exact = name:gsub("([^%w ])", "%%%1")
    requirementPatterns["^" .. exact .. " %(%d+%)$"] = kind
end
registerProfession(182, "Herbalism", "herb")
registerProfession(186, "Mining", "ore")

local function professionLine(text)
    if not text then return end
    local kind = professionLines[text]
    if kind then return kind end
    for pattern, matchKind in pairs(requirementPatterns) do
        if text:match(pattern) then return matchKind end
    end
end

local function cursorKey(value)
    if type(value) == "number" then return cursorKeys[value] end
    if type(value) ~= "string" then return nil end
    -- Native atlas names use cursor_NAME_32 or crosshair_NAME_32. Legacy
    -- textures may return an Interface/Cursor path or its numeric file ID.
    local key = value:lower():match("([^/\\]+)$")
    if not key then return nil end
    key = key:gsub("%.blp$", ""):gsub("^crosshair_", ""):gsub("^cursor_", ""):gsub("_%d+$", "")
    return cursorKeys[key]
end

local function textureKind(texture)
    local atlas = read(texture.GetAtlas, texture)
    if type(atlas) == "string" and atlas ~= "" then return cursorKey(atlas) end
    return cursorKey(read(texture.GetTexture, texture))
        or cursorKey(read(texture.GetTextureFileID, texture))
end

local function cursorKind(unit)
    if not SetUnitCursorTexture then return nil end
    if not probe then
        local frame = CreateFrame("Frame")
        frame:Hide()
        probe = frame:CreateTexture()
    end
    if read(SetUnitCursorTexture, probe, unit, nil, true) ~= true then return nil end
    return textureKind(probe)
end

local function availablePlate(plate)
    return plate and read(plate.IsForbidden, plate) == false
end

local function plateUnit(plate)
    local unit = read(plate.GetUnit, plate) or public(plate.unitToken) or public(plate.namePlateUnitToken)
    if type(unit) == "string" and unit:match("^nameplate%d+$") then return unit end
end

local function plateCursorKind(plate, objectID)
    local frame = plate and public(plate.UnitFrame)
    local softFrame = availablePlate(frame) and public(frame.SoftTargetFrame)
    local icon = availablePlate(softFrame) and public(softFrame.Icon)
    if availablePlate(icon) and read(icon.IsShown, icon) == true then
        local kind = textureKind(icon)
        -- A reused plate can keep the previous target's mail or gathering
        -- icon. Trust a known treasure ID over that artwork, except for quests.
        if kind == "quest" or not ns.TreasureIDs[objectID] then return kind end
    end
end

local function currentPlate()
    if not C_NamePlate then return nil end
    local plate = read(C_NamePlate.GetNamePlateForUnit, target)
    if availablePlate(plate) then
        local unit = plateUnit(plate)
        if not unit or read(UnitIsUnit, unit, target) ~= false then return plate, unit end
    end
    -- Some Forever plates are returned only for their nameplateN token.
    local plates = read(C_NamePlate.GetNamePlates)
    if type(plates) ~= "table" then return nil end
    for _, candidate in ipairs(plates) do
        if availablePlate(public(candidate)) then
            local unit = plateUnit(candidate)
            if unit and read(UnitIsUnit, unit, target) == true then
                return candidate, unit
            end
        end
    end
end

local function tooltipCaption(info)
    local lines = info and public(info.lines)
    local first = type(lines) == "table" and public(lines[1])
    if not first then return end
    local types = Enum and Enum.TooltipDataLineType
    local kind = public(first.type)
    if types and kind ~= nil and (kind == types.QuestTitle or kind == types.QuestObjective or kind == types.QuestPlayer) then return end
    return plainText(public(first.leftText))
end

local function addTooltip(info, hints)
    local lineTypes = Enum and Enum.TooltipDataLineType
    local lines = info and public(info.lines)
    if type(lines) ~= "table" then return end
    local caption = tooltipCaption(info)
    if english and caption then hints.named = hints.named or namedKinds[caption] end
    local ownQuest, ownPlayer, questID = true, true, nil
    for index, entry in ipairs(lines) do
        local line = public(entry)
        if line then
            local lineType = public(line.type)
            if lineTypes and lineType ~= nil then
                if lineType == lineTypes.QuestTitle then
                    local id = public(line.id) or public(line.questID)
                    ownPlayer = true
                    questID = type(id) == "number" and id > 0 and id or nil
                    local log = C_QuestLog
                    ownQuest = not questID or (not ns.IsHiddenQuest(questID)
                        and (not log or (read(log.IsOnQuest, questID) ~= false
                        and not read(log.IsComplete, questID) and not read(log.IsFailed, questID))))
                elseif lineType == lineTypes.QuestPlayer then
                    ownPlayer = ns.IsOwnQuestTooltipPlayer(line)
                elseif lineType == lineTypes.QuestObjective then
                    hints.hasQuestRow = true
                    if ownQuest and ownPlayer then ns.NotePickupRow(hints, questID, line) end
                end
            end
            if index > 1 then
                local left = plainText(public(line.leftText))
                local right = plainText(public(line.rightText))
                hints.skill = hints.skill or professionLine(left) or professionLine(right)
            end
        end
    end
    return caption
end

local function templateID(guid)
    if type(guid) == "string" then
        local id = guid:match("^GameObject%-[^%-]+%-[^%-]+%-[^%-]+%-[^%-]+%-(%d+)%-")
        return tonumber(id)
    end
end

local function plateName(plate)
    local frame = plate and public(plate.UnitFrame)
    local label = availablePlate(frame) and public(frame.name)
    if availablePlate(label) then return plainText(read(label.GetText, label)) end
end

local function relatedQuest(unit)
    return C_QuestLog and read(C_QuestLog.UnitIsRelatedToActiveQuest, unit) == true
end

-- World objects can have a tooltip even when WoW supplies no mouseover unit.
-- Bind its quest rows to the selected object before using them for its marker.
local function matchingWorldTooltip(alternate, guid, ...)
    local hover = read(C_TooltipInfo.GetWorldCursor)
    local objectType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Object or 4
    if not hover or public(hover.type) ~= objectType then return end
    local hoverGUID = public(hover.guid) or read(UnitGUID, "mouseover")
    if type(guid) == "string" and type(hoverGUID) == "string" then
        if hoverGUID == guid then return hover end
        return
    end
    if read(UnitIsUnit, "mouseover", target) == true
        or (alternate and read(UnitIsUnit, "mouseover", alternate) == true) then return hover end
    if read(UnitExists, "mouseover") == true or read(UnitIsGameObject, "mouseover") == true then return end
    local caption = ns.QuestObjectCaptionKey(tooltipCaption(hover))
    if caption then
        for i = 1, select("#", ...) do
            if ns.QuestObjectCaptionKey(select(i, ...)) == caption then return hover end
        end
    end
end

local function isTreasure(id, ...)
    -- False means a known non-treasure shares a loot container's caption.
    local known = ns.TreasureIDs[id]
    if known ~= nil then return known end
    if not english then return false end
    for index = 1, select("#", ...) do
        local key = ns.QuestObjectCaptionKey(select(index, ...))
        if key and ns.TreasureNames[key] then return true end
    end
    return false
end

local function objectInfo(plate, alternate, id, guid)
    local name = plainText(read(UnitName, target))
    local altName = alternate and plainText(read(UnitName, alternate))
    local label = plateName(plate)
    local hints = {}
    local unitCaption, plateCaption, hoverCaption
    if C_TooltipInfo then
        unitCaption = addTooltip(read(C_TooltipInfo.GetUnit, target), hints)
        if alternate then plateCaption = addTooltip(read(C_TooltipInfo.GetUnit, alternate), hints) end
    end
    local needed, resolved = ns.MatchQuestObject(id, hints, name, altName, label, unitCaption, plateCaption)
    if not needed and not resolved and C_TooltipInfo and C_TooltipInfo.GetWorldCursor then
        local hover = matchingWorldTooltip(alternate, guid, name, altName, label, unitCaption, plateCaption)
        if hover then
            hoverCaption = addTooltip(hover, hints)
            needed, resolved = ns.MatchQuestObject(id, hints, hoverCaption)
        end
    end
    local display = hoverCaption or unitCaption or plateCaption or label or name or altName
    if needed or (not resolved and hints.quest) then return "quest", display end
    local allowNativeHint = not resolved and not hints.hasQuestRow
    if allowNativeHint and (relatedQuest(target) or (alternate and relatedQuest(alternate))) then
        return "quest", display
    end
    local cursor = cursorKind(target) or (alternate and cursorKind(alternate)) or plateCursorKind(plate, id)
    if cursor == "quest" then
        if allowNativeHint then return "quest", display end
        cursor = nil
    end
    local knownName = english and (namedKinds[name] or namedKinds[altName] or namedKinds[label] or hints.named)
    local kind = objectKinds[id] or cursor or hints.skill or knownName
    if not kind and isTreasure(id, name, altName, label, unitCaption, plateCaption, hoverCaption) then
        kind = "treasure"
    end
    return kind or "interact", display
end

local function canLootCorpse(unit, guid)
    if type(guid) == "string" and read(UnitIsDead, unit) == true and read(UnitIsPlayer, unit) == false then
        local hasLoot, canLoot = read(CanLootUnit, guid)
        return hasLoot == true and canLoot == true
    end
end

-- A cheap identity check picks up a new interaction even when a target event
-- is late. It never enumerates nameplates or asks the game to choose a target.
function ns.TargetIdentity()
    local guid = read(UnitGUID, target)
    if type(guid) == "string" then return guid end
    return read(UnitIsGameObject, target) == true or read(UnitExists, target) == true
end

-- Filter bursts of unrelated nameplate events before the fallback plate scan.
function ns.IsInteractionUnit(unit)
    unit = public(unit)
    if type(unit) ~= "string" then return false end
    return unit == target or read(UnitIsUnit, unit, target) == true
end

function ns.Detect(withoutPlate)
    -- Forever can expose information on just one token for the same object.
    -- UnitExists can also be false for real gathering nodes.
    local guid = read(UnitGUID, target)
    if type(guid) == "string" and (guid:match("^Player%-")
        or (guid:match("^Creature%-") and read(UnitIsDead, target) == false)) then
        -- Living quest enemies are handled by QuestPlates. A pooled plate
        -- can still describe the previous object as we turn toward an NPC.
        return
    end
    local plate, alternate
    if not withoutPlate then plate, alternate = currentPlate() end
    local alternateGUID = alternate and read(UnitGUID, alternate)
    if type(guid) == "string" and type(alternateGUID) == "string" and guid ~= alternateGUID then
        plate, alternate, alternateGUID = nil, nil, nil
    end
    local objectID = templateID(guid) or templateID(alternateGUID)
    if objectID or read(UnitIsGameObject, target) == true
        or (alternate and read(UnitIsGameObject, alternate) == true) then
        local category, name = objectInfo(plate, alternate, objectID, templateID(guid) and guid or alternateGUID)
        local identity = guid or alternateGUID
        return category, plate, name, objectID, type(identity) == "string" and identity or nil
    end
    if canLootCorpse(target, guid or alternateGUID) or (alternate and canLootCorpse(alternate, alternateGUID or guid)) then
        return "loot", plate, plainText(read(UnitName, target))
    end
end

function ns.InspectTarget()
    local kind, _, name, id = ns.Detect()
    if not kind then return "No readable interaction target." end
    local display = name and name:gsub("[|%c]", " ") or "name unavailable"
    return ("%s  |  object ID %s  |  %s"):format(display, tostring(id or "unavailable"), kind)
end
