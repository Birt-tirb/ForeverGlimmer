# Forever Glimmer

![Forever Glimmer's eight marker icons for quests, interactions, herbs, ore, treasure, loot, fishing and mailboxes](docs/screenshots/00-icon-guide.png)

Forever Glimmer adds small, still icons to **World of Warcraft: Forever**. A sealed envelope marks a mailbox only when WoW reports unread mail. A leaf marks a herb and a crystal marks ore. A gold **!** marks quest pickups, enemies you need to defeat and enemies whose tooltip identifies an item you still need to collect. The hand, chest, pouch and bobber distinguish other usable world objects, treasure, lootable corpses and fishing targets.

[See the markers in game](docs/screenshots/README.md)

[How Glimmer recognises chests and other treasures](docs/treasure-sources.md)

[Read the changelog](CHANGELOG.md)

## Install

Get the packaged addon from [Forever Glimmer on CurseForge](https://www.curseforge.com/wow/addons/forever-glimmer). You can install the ZIP manually using these steps.

1. Download the Forever Glimmer ZIP for **WoW Forever** from CurseForge and extract it.
2. Place the `ForeverGlimmer` folder in `World of Warcraft/_forever_/Interface/AddOns/`. Check that `ForeverGlimmer.toc` is directly inside the addon folder.
3. Start the game and enable **Forever Glimmer** in the AddOns list. This release targets Forever 1.60.1, interface 16001. It requires no other addon.

## In game

Choose **Original**, **Badge** or **Gem** separately for each marker. Open `/fglow`, click **Edit** and use **Style** to preview each choice.

- Click the gold **!** on the minimap or type `/fglow` to open the settings. Drag the minimap button to move it.
- Click **Edit** beside a category to adjust its size, height or native WoW icon visibility. **Hide WoW icons** on the main panel applies your choice to every category.
- Under **Alert sounds**, click **Test treasure** to hear the coin chime. Click **Treasure** to enable it. It is off by default and stays quiet for quest markers. Herb, Ore and Treasure have separate switches and share a volume slider. Use `/fglow volume 0` to mute all three.
- Enable enemy nameplates to see quest markers on eligible creatures. You can keep friendly nameplates off. Glimmer only requests an interaction nameplate while it has an enabled marker for a world object or lootable corpse.
- Use `/fglow inspect` to identify the current interaction target. Use `/fglow off` before uninstalling so Glimmer can restore the interaction settings it changed.

[Full controls and detection behaviour](ForeverGlimmer/README.md)

## Test and package

Run these commands from the repository root with Python 3. The offline checks run the addon under Lua 5.1 with a simulated game client.

```sh
python -m pip install lupa==2.8
python tests/run.py
python tests/package_regression.py
python tools/package.py
```

The packaging script takes the version and module list from the TOC and bundles those modules, the TOC, eight icons, the alert sounds, the addon README and the MIT licence. An independent check verifies every file and its contents before the ZIP goes into `dist/`.

The bundled icons can be regenerated from `tools/GlimmerArt.cs`. To regenerate the original sounds at all ten volume levels, run `python tools/generate_sounds.py` with FFmpeg and its libvorbis encoder available. The game and the packaging script use the bundled files directly.

## License

The combined 0.3.0 distribution is available under GPL-3.0. The original Glimmer components remain available separately under MIT.

The imported lookup in ForeverGlimmer/QuestSources.lua is GPL-3.0. See [credits](ForeverGlimmer/QuestData-NOTICE.md) and [licence](ForeverGlimmer/QuestData-GPL.txt). Rebuild with `python tools/quest_sources.py PATH_TO_FOREVER_DB` using the revision in the credits.

The addon, its original artwork and sounds, and its development tools are released under the [MIT License](LICENSE). World of Warcraft and its game artwork are the property of Blizzard Entertainment. Gameplay imagery in the screenshot gallery remains subject to its respective owners' rights.
