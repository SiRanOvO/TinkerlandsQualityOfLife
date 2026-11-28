# SiRan's Quality of Life Updates

[简体中文](README.md) · **English**

**SiRan's QoL** combines six standalone mods into one package for **standalone Tinkerlands Playtest singleplayer**. Open **Mod Settings** from the title screen to configure each feature independently. Settings save immediately and apply when you enter a world. The first release was verified on Steam Build `26982399`; it does not claim support for the main game branch or multiplayer.

| Feature | What it does |
| --- | --- |
| Target Reforge | Automatically reforge equipment at the blacksmith until you get the affix you selected or stop the process. |
| Fisherman Table | Lets the fisherman move in with a regular Table instead of a Large Table. Other housing requirements are unchanged. |
| Five Gift Amity | Each accepted gift adds one fifth of the maximum amity, regardless of the NPC's gift preference. Turning this off does not reset amity you have earned. |
| Map Auto Explore | Reveals each region when you enter it. This is the only feature off by default. Turning it off does not hide areas already explored. |
| Movable Waypoints | Use a tier-nine tool to dismantle ordinary waypoints. When disabled, no new waypoints can be dismantled, but carried waypoints can still be placed and placed waypoints can still be used. |
| Night Vision | Adds night-vision and cable-visibility controls beside the minimap. Your two in-game preferences are saved separately. |

## Install or upgrade

1. Download `SiRans_QoL_1.0.0.zip` from [GitHub Releases](https://github.com/2686808092/TinkerlandsQualityOfLife/releases). Keep it zipped.
2. If you have any of the six standalone packs listed above, remove those ZIPs from the standalone Playtest `mods` folder, then put the QoL ZIP there.
3. Restart the game and open **Mod Settings** from the title screen.

If a standalone pack is still installed, the title screen lists the conflict and QoL suspends its gameplay features. The native singleplayer menu stays available.

On first setup, QoL can import existing Night Vision and cable-visibility preferences. The waypoint item keeps its original identifier so carried waypoints remain usable after the upgrade. Loose waypoint drops use the game's ordinary drop behavior; the mod does not save them separately. In the reload tests, carried and placed waypoints survived, but ground drops did not.

## Build and integrate

- Run `python build.py` to build the release ZIP.
- Run `python build.py --candidate --example` to build a candidate and a separate test provider ZIP.
- See the [Mod Settings API](SETTINGS_API.md) to register a settings tab from another mod.
