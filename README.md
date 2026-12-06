# Forever Glimmer

![Forever Glimmer's seven marker icons for quests, interactions, herbs, ore, treasure, loot and fishing](docs/screenshots/00-icon-guide.png)

Forever Glimmer adds small, still icons to **World of Warcraft: Forever**. A leaf marks a herb, a crystal marks ore, and a gold **!** marks quest pickups and enemies you still need to kill. The hand, chest, pouch and bobber distinguish ordinary interactions, treasure, lootable corpses and fishing targets.

[See the markers in game](docs/screenshots/README.md)

## Install

Get the packaged addon from [Forever Glimmer on CurseForge](https://www.curseforge.com/wow/addons/forever-glimmer). You can install the ZIP manually using these steps.

1. Download the Forever Glimmer ZIP for **WoW Forever** from CurseForge and extract it.
2. Place the `ForeverGlimmer` folder in `World of Warcraft/_forever_/Interface/AddOns/`. Check that `ForeverGlimmer.toc` is directly inside the addon folder.
3. Start the game and enable **Forever Glimmer** in the AddOns list. This release targets Forever 1.60.1, interface 16001. It requires no other addon.

## In game

- Click the gold **!** on the minimap or type `/fglow` to open the settings. Drag the minimap button to move it.
- Click **Edit** beside a category to adjust its size, height or native WoW icon visibility. **Hide WoW icons** on the main panel applies your choice to every category.
- Enable enemy nameplates to see the quest icon on each visible creature that counts towards an unfinished kill objective. Object markers follow the target chosen by the game's Interact Key system.
- Use `/fglow inspect` to identify the current interaction target. Use `/fglow off` before uninstalling so Glimmer can restore the interaction settings it changed.

[Full controls and detection behaviour](ForeverGlimmer/README.md)

## Test and package

Run these commands from the repository root with Python 3. The offline checks run the addon under Lua 5.1 with a simulated game client.

```sh
python -m pip install lupa==2.8
python tests/run.py
python tools/package.py
```

The packaging script reads the version from the TOC, verifies the game's install layout and icon files, and writes the installable ZIP to `dist/`. The seven bundled icons can be regenerated with the C# source in `tools/GlimmerArt.cs`.

## License

The addon, its original icon artwork and its development tools are released under the [MIT License](LICENSE). World of Warcraft and its game artwork are the property of Blizzard Entertainment. Gameplay imagery in the screenshot gallery remains subject to its respective owners’ rights.
