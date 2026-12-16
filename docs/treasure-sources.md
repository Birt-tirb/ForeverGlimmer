# How Glimmer recognises treasure

The [catalogue](../ForeverGlimmer/Treasures.lua) contains 2,606 world object IDs and 956 English names in 0.2.13. Those totals include other loot containers and alternate names. Many different IDs can have the same name. This build targets **WoW Forever**. The other game versions provide reference data for shared or returning objects.

## Which icon appears

Glimmer checks the object WoW selected. An unfinished quest objective takes priority over treasure. Gathering, fishing and mail keep their existing detection rules. The game can provide an ID before the name or tooltip becomes available.

| Example | Result |
| --- | --- |
| Dented Chest, IDs 626718 and 626752 | Amber chest even when the game gives only the ID |
| Large Iron Bound Chest, IDs 74447 and 75295–75297 | Amber chest for each variant |
| Felix’s Chest, ID 178084 | Gold **!** while needed for A Refugee’s Quandary |
| Dark Coffer, ID 160845 | Amber chest |
| Dark Coffer door, ID 174565 | No treasure marker even if its caption matches the coffer |
| Bare caption “Chest” | Requires a recognised ID |
| ID 457387 | Depends on the caption. Classic lists Heirloom Coffer and Forever lists Dwarven Heirloom. Only the former name matches treasure. |

An English name can identify an unknown template. Glimmer normalises colour codes, capitalisation, spacing and apostrophes, then compares the full caption. It checks only the selected object's name, verified nameplate and tooltip titles. A mention in descriptive text cannot mark an unrelated object. Other languages use template IDs for treasure.

## Sources checked on 16 December 2026

- **Forever** — [Icy Veins world objects](https://db.icy-veins.com/wow-forever/objects/chest/), [WoW4ever objects](https://guide.wow4ever.se/en/objects) and [Forever Quest Log](https://foreverquestlog.com/objects/type/chests/). The database type “Chest” also covers gathering nodes and quest pickups such as Fallen Logs. We checked the actual names and purposes before including objects.
- **Classic Era and Season of Discovery** — [Classic objects](https://www.wowhead.com/classic/objects?filter=na=chest) and [CMaNGOS Classic data](https://github.com/cmangos/classic-db/tree/master/Full_DB).
- **Burning Crusade through Mists of Pandaria** — Wowhead object records for [Burning Crusade](https://www.wowhead.com/tbc/objects?filter=na=chest), [Wrath](https://www.wowhead.com/wotlk/objects?filter=na=chest), [Cataclysm](https://www.wowhead.com/cata/objects?filter=na=chest) and [Mists](https://www.wowhead.com/mop-classic/objects?filter=na=chest). [AzerothCore world data](https://github.com/azerothcore/azerothcore-wotlk/tree/4d9d1d4b5723e819c5c390f6ca1177283dbfb8e3/data/sql/base/db_world) helped distinguish objects, their loot and quest-only items.
- **Retail** — [Wowhead containers](https://www.wowhead.com/objects/containers), [treasures](https://www.wowhead.com/objects/treasures), chest searches split [below](https://www.wowhead.com/objects/name:chest?filter=15;4;324053) and [above](https://www.wowhead.com/objects/name:chest?filter=15;1;324053) the result boundary, and separate searches for names such as coffer, footlocker, cache and strongbox.

The addon makes no online requests. These sources can disagree and new patches can add templates. A catalogue entry does not imply that an object is currently available in Forever.

## Checking a new chest

1. Stand beside it and type `/fglow inspect`. Record the name, object ID, zone and whether an active quest needs it.
2. Verify the world object ID, especially if the same caption appears on a quest giver or trap. Add the name and IDs to `Treasures.lua`. Use an ID alone for a generic caption and a name alone for a conflicting ID.
3. Add a representative case in [the treasure tests](../tests/treasure_checks.lua). Run `python tests/run.py` and `python tests/package_regression.py`. The Lua suite exercises every ID and English name separately and checks that quest markers and category settings still work.
