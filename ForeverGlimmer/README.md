# Forever Glimmer

Version 0.3.3 for World of Warcraft: Forever 1.60.1 (interface 16001).

If interaction targeting is off, Glimmer warns you in chat. Open /fglow outside combat and click **Repair Interaction Settings** to enable interaction targeting for all input methods. This leaves friendly nameplates and other overrides alone.

Glimmer checks the selected object's ID against unfinished journal objectives. This can reveal the gold **!** before mouseover even when a container has a different name from its contents. If WoW withholds the ID and other hints, the hand may remain until hover.

The combined Forever Glimmer 0.3.3 package is distributed under GPL-3.0. QuestSources.lua uses Polestar Guides forever-db 2026.12.1. See QuestData-NOTICE.md and QuestData-GPL.txt. The original Glimmer code and artwork remain separately available under MIT (LICENSE).

Source and lookup generator: https://github.com/Birt-tirb/ForeverGlimmer

Open `/fglow`, click **Edit** beside a category and click **Style** to cycle through Original, Badge and Gem. Each category remembers its own choice.

Forever Glimmer places a still icon over the nearby object chosen by the game's interaction system. A quest pickup can show a gold exclamation mark, and a usable lever can show an ivory hand. WoW selects one interaction target at a time.

Glimmer also marks visible enemies with a gold **!** when you need to defeat them or their own tooltip identifies an item you still need for a quest. In **Feathers for Binding**, Shadowgale Shrieklings are a known source. They show the quest marker even if the feather tooltip is missing. At **20/20 Pristine Shriekling Feathers**, their marker clears unless you still need those mobs for another objective. Several enemies can carry the icon at once, even for an untracked quest.

Ground pickups can show the gold **!** even when WoW gives them the ordinary hand cursor. Glimmer checks the object's identity and its name against unfinished collection objectives in your journal. If WoW supplies a name or tooltip late, the marker can change while you stay on the same target. In **A Refugee's Quandary**, Felix's Box, Chest and Bucket of Bolts each follow their own **0/1** objective. Collecting one clears its quest marker while the other two can still show theirs.

In **Finding Warmth**, a **Fallen Log** shows the gold **!** as soon as WoW identifies it, even if your mouse is elsewhere. Glimmer checks how much **Mostly Dry Firewood** you still need. The quest marker clears at **14/14** or if you abandon the quest.

## Install

1. Open the WoW Forever installation folder, then `_forever_\Interface\AddOns`.
2. Extract the `ForeverGlimmer` folder from the ZIP directly into `AddOns`. The resulting path should end in `AddOns\ForeverGlimmer\ForeverGlimmer.toc`.
3. Start or restart the Forever client. Enable **Forever Glimmer** in the AddOns list at character selection.
4. Click the gold **!** on the left edge of the minimap to open the **All icons** size slider. Drag the button around the rim to move it. Its position is saved between sessions. You can also use `/fglow` or the game's AddOns settings. The default is 56 UI pixels at 85% opacity.

Move the **All icons** slider to change the default size. Click **Edit** beside a category to change its own size and placement. **Use default** links its size back to the shared slider. The preview shows the selected size, and an active world marker moves as you adjust its height.

**Hide WoW icons** sits beside **Markers on** at the top of the main panel. It controls all eight categories. **Mixed** means some categories hide the WoW icon and others show it. Click **Mixed** or **Off** to turn hiding on for all categories. Click **On** to turn it off for all. To change a single category, use its **Edit** button. Existing choices carry over when you update.

For the green leaf, click **Edit** beside **Herb**. **Hide WoW icon while Glimmer is shown** starts on for herbs. Glimmer temporarily hides the native soft-target artwork when it can place a leaf at the herb and restores the previous setting when the replacement goes away. Changes restricted by combat finish when combat ends. Each other category starts with this option off and has its own toggle. If a separate friendly or enemy target also needs WoW's shared world-space icon setting, Glimmer leaves that layer visible for both.

Drag **World icon height** towards **Lower** or **Higher** to move an individual category by up to 120 UI pixels from its automatic position. **Reset height** returns it to zero. Glimmer still allows room for a visible name or health bar. The **Nearby** cue keeps its fixed position when WoW supplies no usable object anchor.

To update, close WoW, extract over the existing addon folder, and relaunch. Version 0.2 settings carry over. For a direct update from 0.1.0, the old 26-pixel default moves to 56 on first load.

## Alert sounds

Open `/fglow` or click the minimap button. Under **Alert sounds**, click **Test treasure** to hear a short clink of coins. **Treasure** is off by default. Click it to enable automatic chimes for chests. A chest marked with the gold **!** stays quiet, even if you finish the objective while standing beside it.

The rising **Herb** chime and metallic **Ore** tap start enabled. Each sound has its own switch and test button. You can preview a sound even when its switch is off. All three share one volume slider, set to **60%** on a fresh install. Adjust it in 10% steps from **0%** (muted, including previews) to **100%**.

Automatic alerts follow enabled markers, including the **Nearby** cue. Glimmer plays one sound per sighting and suppresses repeats for eight seconds after the last sighting. When WoW provides unique IDs, two different objects of the same type can alert separately.

If the tests are silent, check that sound and sound effects are enabled in WoW. Glimmer plays its sounds through the effects channel and leaves your game volume settings alone.

## Icons

| Icon | Appears for |
| --- | --- |
| Gold exclamation mark | A quest object, an enemy needed for a kill objective, or an enemy identified as a source of a quest item you still need. |
| Ivory hand | Other selected world objects, including objects with too little information to classify. |
| Green sprig | A recognised herb node. |
| Blue crystals | A recognised ore vein or mineral deposit. |
| Amber chest | A recognised chest, coffer, footlocker, strongbox or other treasure. |
| Mauve pouch | A dead non-player unit that the game says you can loot. |
| Blue bobber | A recognised fishing bobber or school when selected as the interaction target. |
| Sealed envelope | A mailbox when WoW reports unread mail. |

Glimmer can identify a treasure as soon as WoW supplies a known object ID, regardless of the game language. On English clients it also checks exact names such as **Large Iron Bound Chest** and **Dented Footlocker**. If the chest is an unfinished quest objective, the gold **!** takes priority. A generic name such as **Chest** needs a recognised ID. If you find a missed treasure, stand beside it and type `/fglow inspect` to check its name, ID and marker.

The envelope follows WoW's new mail notification. Once it clears, a recognised mailbox shows no envelope, hand or **Nearby** cue, even if you keep read letters in your inbox. The marker updates while you stand beside the mailbox. If WoW hasn't supplied a mail status yet, Glimmer keeps the marker hidden.

Use **Mail** to toggle mailbox markers independently of **Interact**. Click **Edit** beside **Mail** to change the envelope's size, height or native WoW icon visibility when the envelope appears. With **Mail** enabled and no unread mail, Glimmer also hides WoW's mailbox icon wherever the client allows it without affecting other targets. An active quest objective still gets the gold **!**.

The resource icons also cover Forever starter nodes such as Wilted Peacebloom, Stunted Silverleaf and Poor Copper Vein. A plain hand can change to a leaf or crystals while approaching the same target as WoW supplies more information. If a node continues to show a hand, stand beside it and type `/fglow inspect` to see what the game reported.

The interaction icon appears as soon as WoW reports a recognised interaction target. It sits directly over WoW's interaction icon when there is room. If the selected size would cover the name or health bar, Glimmer places its icon above them. Near the top of the screen it can move below the bar. If WoW identifies an object before providing a usable nameplate, a **Nearby** cue appears below the centre of the screen until the plate becomes available. Combat hides the interaction marker.

For quest enemies, enable enemy nameplates in WoW (default key **V**). **Quest** controls the gold icon for kills, item-drop sources and ground pickups. Use **Edit** to adjust its size and height. Glimmer matches the item objective on the enemy's own tooltip to your unfinished quest. If WoW withholds that information, the enemy can go unmarked. This can happen in dungeons and raids.

## Detection distance

Glimmer requests 60 yards for interaction reporting and object nameplates, keeps higher existing values, and asks the game to report targets from all sides before you can click them. The client decides the effective distance for each object. Other Forever addons report that herbs and ore commonly become available at about 15 yards. To see the range values your client accepted, type `/fglow status`.

## Controls

| Command | Action |
| --- | --- |
| `/fglow` or `/fglow preview` | Open the icon size slider, visibility controls and actual-size preview. Drag the panel to move it and press Escape to close it. |
| `/fglow size 72` | Set the default size from 16 to 96 UI pixels. Categories with their own sizes keep those settings. |
| `/fglow size mail 48` | Set only the mailbox envelope to 48. Other category keys are `quest`, `interact`, `herb`, `ore`, `treasure`, `loot` and `fish`. |
| `/fglow size loot 40` | Set only the loot pouch to 40. |
| `/fglow size loot default` | Make the loot pouch follow the default size again. |
| `/fglow opacity 70` | Set opacity from 20 to 100 percent. |
| `/fglow volume 40` | Set alert volume to the nearest 10%. Use `/fglow volume` to check the current setting or `/fglow volume 0` to mute all three alerts. |
| `/fglow off` or `/fglow on` | Disable or enable live markers. |
| `/fglow status` | Print icon settings, current marker and the game's configured interaction and object-nameplate distances. |
| `/fglow inspect` | Show the available name, object ID and category for the current interaction target. This helps identify a node that still displays the hand. |

Enabling Glimmer requests the game's Interact Key, game-object icons and the detection settings described above. Glimmer only requests an interaction nameplate for an enabled world-object or loot marker. Approaching a vendor, trainer or other living friendly NPC leaves nameplate visibility to your own WoW settings. Turning Glimmer off outside combat restores the settings it still controls. Use `/fglow off` before removing the addon.
