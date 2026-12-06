# Forever Glimmer

Version 0.2.5 for World of Warcraft: Forever 1.60.1 (interface 16001).

Forever Glimmer places a still icon over the nearby object chosen by the game's interaction system. A quest pickup can show a gold exclamation mark, and a usable lever can show an ivory hand. WoW selects one interaction target at a time.

Glimmer also marks visible NPC nameplates with a gold **!** when the NPC counts towards an unfinished kill objective in your own quest journal. Several enemies can have the icon at once. They don't need to be targeted or moused over, and the quest can be untracked. When you finish the objective or abandon the quest, its markers clear unless another quest still requires those kills.

Ground pickups can show the gold **!** even when WoW gives them the ordinary hand cursor. Glimmer checks the object's identity and its name against unfinished collection objectives in your journal. In **A Refugee's Quandary**, Felix's Box, Chest and Bucket of Bolts each follow their own **0/1** objective. Collecting one clears its quest marker while the other two can still show theirs.

## Install

1. Open the WoW Forever installation folder, then `_forever_\Interface\AddOns`.
2. Extract the `ForeverGlimmer` folder from the ZIP directly into `AddOns`. The resulting path should end in `AddOns\ForeverGlimmer\ForeverGlimmer.toc`.
3. Start or restart the Forever client. Enable **Forever Glimmer** in the AddOns list at character selection.
4. Click the gold **!** on the left edge of the minimap to open the **All icons** size slider. Drag the button around the rim to move it. Its position is saved between sessions. You can also use `/fglow` or the game's AddOns settings. The default is 56 UI pixels at 85% opacity.

Move the **All icons** slider to change the default size. Click **Edit** beside a category to change its own size and placement. **Use default** links its size back to the shared slider. The preview shows the selected size, and an active world marker moves as you adjust its height.

**Hide WoW icons** sits beside **Markers on** at the top of the main panel. It controls all seven categories. **Mixed** means some categories hide the WoW icon and others show it. Click **Mixed** or **Off** to turn hiding on for all categories. Click **On** to turn it off for all. To change a single category, use its **Edit** button. Existing choices carry over when you update.

For the green leaf, click **Edit** beside **Herb**. **Hide WoW icon while Glimmer is shown** starts on for herbs. Glimmer temporarily hides the native soft-target artwork when it can place a leaf at the herb and restores the previous setting when the replacement goes away. Changes restricted by combat finish when combat ends. Each other category starts with this option off and has its own toggle. If a separate friendly or enemy target also needs WoW's shared world-space icon setting, Glimmer leaves that layer visible for both.

Drag **World icon height** towards **Lower** or **Higher** to move an individual category by up to 120 UI pixels from its automatic position. **Reset height** returns it to zero. Glimmer still allows room for a visible name or health bar. The **Nearby** cue keeps its fixed position when WoW supplies no usable object anchor.

To update, close WoW, extract over the existing addon folder, and relaunch. Version 0.2 settings carry over. For a direct update from 0.1.0, the old 26-pixel default moves to 56 on first load.

## Icons

| Icon | Appears for |
| --- | --- |
| Gold exclamation mark | A quest interaction or ground pickup, and living NPCs you still need to kill for a quest. |
| Ivory hand | Other selected world objects, including objects with too little information to classify. |
| Green sprig | A recognised herb node. |
| Blue crystals | A recognised ore vein or mineral deposit. |
| Amber chest | A recognised treasure chest. |
| Mauve pouch | A dead non-player unit that the game says you can loot. |
| Blue bobber | A recognised fishing bobber or school when selected as the interaction target. |

The resource icons also cover Forever starter nodes such as Wilted Peacebloom, Stunted Silverleaf and Poor Copper Vein. A plain hand can change to a leaf or crystals while approaching the same target as WoW supplies more information. If a node continues to show a hand, stand beside it and type `/fglow inspect` to see what the game reported.

The interaction icon appears as soon as WoW reports a recognised interaction target. It sits directly over WoW's interaction icon when there is room. If the selected size would cover the name or health bar, Glimmer places its icon above them. Near the top of the screen it can move below the bar. If WoW identifies an object before providing a usable nameplate, a **Nearby** cue appears below the centre of the screen until the plate becomes available. Combat hides the interaction marker.

For quest enemies, enable enemy nameplates in WoW (default key **V**). The **Quest** row on the minimap panel controls the gold icon for both kills and pickups. Use **Edit** there to adjust size and height. The addon can mark enemies in combat wherever WoW supplies their quest information. Dungeon and raid nameplates can lack that information. An enemy that only drops a quest item does not get a kill marker.

## Detection distance

Glimmer requests 60 yards for interaction reporting and object nameplates, keeps higher existing values, and asks the game to report targets from all sides before you can click them. The client decides the effective distance for each object. Other Forever addons report that herbs and ore commonly become available at about 15 yards. To see the range values your client accepted, type `/fglow status`.

## Controls

| Command | Action |
| --- | --- |
| `/fglow` or `/fglow preview` | Open the icon size slider, visibility controls and actual-size preview. Drag the panel to move it and press Escape to close it. |
| `/fglow size 72` | Set the default size from 16 to 96 UI pixels. Categories with their own sizes keep those settings. |
| `/fglow size loot 40` | Set only the loot pouch to 40. Other category keys are `quest`, `interact`, `herb`, `ore`, `treasure` and `fish`. |
| `/fglow size loot default` | Make the loot pouch follow the default size again. |
| `/fglow opacity 70` | Set opacity from 20 to 100 percent. |
| `/fglow off` or `/fglow on` | Disable or enable live markers. |
| `/fglow status` | Print icon settings, current marker and the game's configured interaction and object-nameplate distances. |
| `/fglow inspect` | Show the available name, object ID and category for the current interaction target. This helps identify a node that still displays the hand. |

Enabling Glimmer requests the game's Interact Key, game-object icons, interaction nameplates and the detection settings described above. Turning it off outside combat restores the values it changed if they are still under its control. Choose `/fglow off` before removing the addon. The game and other addons may also draw their own indicators.
