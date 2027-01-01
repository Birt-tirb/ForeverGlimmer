# Changelog

## 0.3.4 - 1 January 2027

- Quest object markers now work with collapsed quest log headings across 326 imported quests. Both Skyhopper variants stay marked for Bugged while you still need enchanted kills.
- If quest data fails to load, Glimmer retries after three seconds and again six seconds later. Retries stop when the data arrives or the quest leaves your journal.

## 0.3.3 - 31 December 2026

- Catching Wind now shows the quest marker over Windstone Formations before mouseover, even when WoW reports monster credit. The marker clears at 6/6 or if you abandon the quest.
- Includes the interaction warning and Repair Interaction Settings button from 0.3.2. If targeting is off, open /fglow outside combat to restore it.

## 0.3.2 - 28 December 2026

- Warn once when interaction targeting is off and object markers may be missing. Open /fglow and click Repair Interaction Settings outside combat to restore targeting without changing other settings.

## 0.3.1 - 28 December 2026

- Bugged now marks both local Skyhopper variants in Valanaar before mouseover. Only enchanted kills count. Markers clear at 8/8.

## 0.3.0 - 26 December 2026

- Recognise quest objects on approach using 443 object IDs from Polestar and the existing Fallen Log correction.
- Check each objective separately, including shared objects and items found in multiple containers. Ordinary loot sources are excluded from the imported list.

## 0.2.17 - 24 December 2026

- Shimmerweed Baskets now show the quest marker on approach during The Perfect Stout. The marker clears when you have all six Shimmerweeds.

## 0.2.16 - 24 December 2026

- Choose Original, Badge or Gem for each marker. Open /fglow, click Edit and use Style to preview each choice. Existing markers keep their original look.

## 0.2.15 - 21 December 2026

- Added Treasure Chime, a short clink of coins when Glimmer marks a treasure chest. The sound is off by default. Open /fglow, find Alert sounds and click Treasure to enable it.
- Click Test treasure to hear a sample before switching it on. Herb, Ore and Treasure share the volume slider. Your existing sound settings stay the same.
- The chime plays once per sighting. Returning within eight seconds stays quiet, as do quest markers and hidden treasure markers.

## 0.2.14 - 19 December 2026

- Fixed a bug that could hide a Dented Chest or another known treasure when WoW reused a nameplate that still showed a mailbox icon.
- A leftover mining or herbalism icon can no longer replace the amber chest or trigger a gathering sound for that treasure.
- Active quest objectives still take priority and show the gold **!**.

## 0.2.13 - 16 December 2026

- Expanded the amber chest marker to cover more treasures, including Large Iron Bound Chests, Mithril Bound Chests, Dented Footlockers, coffers and strongboxes.
- Glimmer checks known object IDs in every language and recognises exact English names when the ID is missing or new. It can update the hand as soon as WoW supplies a matching name.
- Unfinished quest objectives keep the gold **!**. Known traps, doors and quest givers that share a chest name are excluded from the treasure marker.

## 0.2.12 — 14 December 2026

- Fixed a hand icon on Fallen Logs during Finding Warmth. The gold **!** now appears as soon as WoW identifies the log, without waiting for you to mouse over it.
- The marker follows your Mostly Dry Firewood progress even when the quest log section is collapsed. It clears at 14/14 or if you abandon the quest.

## 0.2.11 — 14 December 2026

- Mailboxes now show the sealed envelope only when WoW reports unread mail. Once that notification clears, the envelope disappears without leaving a hand or Nearby marker.
- The marker updates when mail arrives or you check your inbox, even if you stay beside the same mailbox.
- With Mail enabled, Glimmer also hides WoW's mailbox interaction icon when it can do so without hiding another target's icon. Your existing Mail settings carry over.

## 0.2.10 — 14 December 2026

- Mailboxes now show a parchment envelope with a red wax seal. Other usable objects still show the hand, and active quest objectives keep their gold exclamation mark.
- Open /fglow and choose Edit beside Mail to set the envelope's size, height or WoW icon visibility. You can toggle Mail independently of Interact.
- Glimmer recognises 127 mailbox IDs and can also use the mail cursor or the exact English name Mailbox. If WoW supplies the name late, the hand changes to an envelope automatically.

## 0.2.9 — 14 December 2026

- Herbs play a soft two-note chime and mining nodes make a short metallic tap when Glimmer first marks them.
- Open /fglow or click the minimap button to find Gathering sounds. Switch each alert on or off and use Test herb or Test ore to hear it.
- Both alerts start at 60% volume. Adjust the shared slider in 10% steps or type /fglow volume 40. Set it to 0 to mute both sounds. Your settings carry over between sessions.
- Staying near a node or briefly looking away and back keeps the alert quiet. Different nodes can still sound separately.

## 0.2.8 — 13 December 2026

- Fixed a nameplate loop that could cause flickering when Treasure or another marker category was switched off.
- Quest markers now catch up when WoW supplies an object name or enemy tooltip late. A Dented Chest can switch to the gold quest icon even with Treasure switched off.
- Completed pickups and hidden quests no longer leave misleading quest markers. An item still needed for another active quest stays marked.
- Loot pouches clear when a corpse runs out of loot. Nearby markers reattach when a temporarily hidden nameplate returns.
- Reduced unnecessary nameplate scans in crowded areas and spread background quest checks across frames.
- Kept markers inside the top and bottom screen edges at the default height, including loot on custom nameplates.
- Improved restoration of WoW interaction settings after temporary read or write failures.
- Added release checks for missing or unexpected files in the addon ZIP.

## 0.2.7 — 12 December 2026

- Both Dented Chest variants on Zephras Isle now show the treasure chest icon as soon as WoW supplies the object ID. Glimmer also recognises the exact English name when the ID is unavailable.

## 0.2.6 — 9 December 2026

- Friendly NPCs such as vendors and trainers no longer gain a nameplate from Glimmer when you approach. Glimmer requests an interaction nameplate only while marking a world object or a lootable corpse, and respects your own nameplate settings.
- The gold quest icon now also marks enemies whose tooltip identifies an item you still need for an active quest. The icon clears when you have enough, unless another objective still needs that enemy.
- For Feathers for Binding, Shadowgale Shrieklings show the quest icon even when their tooltip omits the feathers. The marker clears at 20/20 Pristine Shriekling Feathers.

## 0.2.5 — 6 December 2026

- Quest pickups with a generic hand cursor can show the gold quest icon when their names match unfinished collection objectives in your journal.
- In A Refugee's Quandary, Felix's Box, Chest and Bucket of Bolts each follow their own objective progress.
