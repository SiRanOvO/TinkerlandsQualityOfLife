# SiRan's Quality of Life Updates

[简体中文](README.md) · **English** · [Download the latest release](https://github.com/SiRanOvO/TinkerlandsQualityOfLife/releases/latest) · [Release history](https://github.com/SiRanOvO/TinkerlandsQualityOfLife/releases)

**SiRan’s QoL** is a growing collection of quality-of-life improvements for Tinkerlands that reduces repetitive tasks and makes exploration and everyday play smoother. Enable optional features in Mod Settings.

## Install or upgrade

1. Open the [latest release](https://github.com/SiRanOvO/TinkerlandsQualityOfLife/releases/latest) and download `SiRans_QoL_1.7.0.zip` under **Assets**, not GitHub’s automatically generated **Source code** archive.
2. Exit the game and put the ZIP in the `mods` folder of your Tinkerlands installation. **Do not extract it.** When upgrading, replace the previous QoL ZIP.
3. Launch the game and open **Mod Settings** from the title screen. GPS, Map Auto Explore, NPC Quest Refresh, Phoenix Mount Phasing, and Auto Pickup Range Adjustment are off by default.

If you used any of the legacy standalone mods, remove their old ZIPs as well. If the title screen reports a conflict, QoL pauses its features until you remove the conflicting pack and restart. The game’s singleplayer menu remains available. Waypoints keep their original item ID, and first-time setup can import your old Night Vision and cable-visibility preferences.

## Features

| Category | Feature | What it does |
| --- | --- | --- |
| Maps | **GPS** | NPC radar, boss portrait badges with directional arrows, map pins, death markers, and automatic walking. |
| Maps | **Map Auto Explore** | Reveals a region when you enter it. Disabling it does not hide areas you already explored. |
| Maps | **Movable Waypoints** | Dismantle ordinary waypoints with a tier-nine tool. Disabling this feature does not affect placing carried waypoints or using vanilla fast travel. |
| Gear | **Target Reforge** | Choose an affix at the blacksmith and reforge automatically until it rolls or you stop. |
| Town | **Fisherman Table** | A regular Table satisfies the fisherman’s furniture requirement. Other housing requirements are unchanged. |
| Town | **Five Gift Amity** | Each accepted gift gives one fifth of maximum amity, regardless of gift preference. Existing amity is not reset. |
| Town | **NPC Quest Refresh** | Click the blue arrow below the abandon button to swap the current repeatable quest for another from the base-game pool. Progress on the replaced quest is cleared. |
| Town | **Restore Penguin Interest** | In singleplayer, earn the vanilla rate on your full vault balance. You can still collect only once per day. On by default. Turn it off to restore the 10 gold payout cap. |
| Travel | **Phoenix Mount Phasing** | In singleplayer, Day and Night Phoenix mounts can pass through obstacles other than walls. Water and webs no longer slow them down. Speed boosts from paths still apply. |
| Loot | **Auto Pickup Range Adjustment** | In singleplayer, click the backpack beside the minimap to cycle between the whole game view, within 1.5 tiles of the player, and no auto pickup. The mode is saved; disabling the feature in Mod Settings restores vanilla pickup. |
| Mobs | **Banner Range Adjustment** | In singleplayer, a monster banner on any island blocks matching natural spawns across all islands in the same save, without affecting statues. Removing the last matching banner in the save restores vanilla spawning. On by default. |
| Codex | **Undiscovered Previews** | Shows faded art in the Codex, island collection rewards, and crafting stations. Locked Codex entries, crafting recipes, and Bard songs show their names. The Codex also shows discovery hints. Crafting, effect descriptions, and drops still follow the original unlock rules. Always on. |
| Fuel | **Fuel Machine Chest Supply** | If the backpack cannot cover a connected statue's cost, the Fuel Machine checks all unlocked storage chests within three tiles, including regular, big, and Astral chests. The shared Astral inventory counts once. The machine uses only the Monster Fuel required if there is enough in total. On by default; can be turned off in Mod Settings. |
| Display | **Night Vision** | Adds separate night-vision and cable-visibility controls beside the minimap, with independently saved preferences. |

The Windows drawing and chest-supply bridge verifies the running game build. It supports Steam public build `27119567` and leaves the original behavior intact on unmatched builds.

## GPS quick start

Enable **GPS** in **Mod Settings**, enter a singleplayer world, and open the full map. The GPS panel is on the left of the full map; pins and routes can still appear on the minimap.

| To… | Do this |
| --- | --- |
| Place or edit a pin | Select a pin type and click the map. Select a pin and hover over it to rename or delete it. Vanilla waypoints can only be renamed. |
| Get a direction cue | Left-click a pin or entity. A boss indicator appears only when the boss is fully off-screen. |
| Walk automatically | Right-click a location or pin on the full map, then close the map to start walking. Manual movement, item use, or damage stops the route. |
| Approach an unreachable target | For a target inside an obstacle, sealed area, or fog, GPS stops at the closest safe edge you can reach. When two landing points are equally close to the click, GPS favors the shorter route. |

Routes stay within the current region. Only the latest death per island is marked, and those markers disappear when you restart the game. See the [detailed GPS guide in Simplified Chinese](GPS.md) for additional controls.

QoL uses Simplified Chinese in both Chinese game locales and English in all other locales.

## Documentation and support

- [Report an issue](https://github.com/SiRanOvO/TinkerlandsQualityOfLife/issues): include the game version, QoL version, steps to reproduce, and a screenshot or error log if available.
- [Build and integrate](BUILDING.md) · [Mod Settings API](SETTINGS_API.md) · [Project provenance](PROVENANCE.md)
- Version-by-version notes are published only on [GitHub Releases](https://github.com/SiRanOvO/TinkerlandsQualityOfLife/releases).
