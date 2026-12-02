# SiRan's Quality of Life Updates

[简体中文](README.md) · **English**

**SiRan's QoL** combines six standalone Tinkerlands mods into one package. Open **Mod Settings** from the title screen to configure each feature independently. Settings save immediately and apply when you enter a world.

| Feature | What it does |
| --- | --- |
| Target Reforge | Automatically reforge equipment at the blacksmith until you get the affix you selected or stop the process. |
| Fisherman Table | Lets the fisherman move in with a regular Table instead of a Large Table. Other housing requirements are unchanged. |
| Five Gift Amity | Each accepted gift adds one fifth of the maximum amity, regardless of the NPC's gift preference. Turning this off does not reset amity you have earned. |
| Map Auto Explore | Reveals each region when you enter it. Off by default. Turning it off does not hide areas already explored. |
| Movable Waypoints | Use a tier-nine tool to dismantle ordinary waypoints. When disabled, no new waypoints can be dismantled, but carried waypoints can still be placed and placed waypoints can still be used. |
| Night Vision | Adds night-vision and cable-visibility controls beside the minimap. Your two in-game preferences are saved separately. |

## Install or upgrade

1. Download `SiRans_QoL_1.2.0.zip` from [GitHub Releases](https://github.com/SiRanOvO/TinkerlandsQualityOfLife/releases). Keep it zipped and replace the previous QoL ZIP when upgrading.
2. Place the QoL ZIP in the game's `mods` folder. If any of the six standalone packs listed above are present, remove their ZIPs from that folder.
3. Restart the game and open **Mod Settings** from the title screen.

If a standalone pack is still installed, the title screen lists the conflict and QoL suspends its gameplay features. The native singleplayer menu stays available.

On first setup, QoL can import existing Night Vision and cable-visibility preferences. The waypoint item keeps its original identifier so carried waypoints remain usable after the upgrade. Loose waypoint drops use the game's ordinary drop behavior; the mod does not save them separately. In the reload tests, carried and placed waypoints survived, but ground drops did not.

## New in 1.2.0

**Phoenix Mount Phasing** is off by default. Enable it in **Mod Settings** to ride the Day or Night Phoenix through obstacles such as furnaces in singleplayer. Walls still block both mounts.

### Maps, quests and language

QoL uses Simplified Chinese in both Chinese game locales and English in all other locales.

- Live map rendering: placing or removing an interactable updates its map cell on the minimap and full map. This is always on and does not reveal unexplored terrain.
- Enable **NPC Quest Refresh** in **Mod Settings** to show a blue circular-arrow icon centered directly below the abandon button on repeatable quests. Hover over the icon to see **Refresh Quest**. The tooltip disappears when the pointer leaves. Clicking the icon replaces this NPC’s quest with another from the native pool and clears progress on the replaced quest.

## Build and integrate

- Run `python build.py` to build the release ZIP.
- Run `python build.py --candidate --example` to build a candidate and a separate test provider ZIP.
- See the [Mod Settings API](SETTINGS_API.md) to register a settings tab from another mod.
