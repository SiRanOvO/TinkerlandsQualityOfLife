# SiRan's Quality of Life Updates

[简体中文](README.md) · **English** · [Download the latest release](https://github.com/SiRanOvO/TinkerlandsQualityOfLife/releases/latest) · [Release history](https://github.com/SiRanOvO/TinkerlandsQualityOfLife/releases)

**SiRan’s QoL** is a growing collection of quality-of-life improvements for Tinkerlands that reduces repetitive tasks and makes exploration and everyday play smoother. Enable optional features in Mod Settings.

## Install or upgrade

1. Close the game. Download `SiRans_QoL_1.9.0.zip` under **Assets** on the [latest release](https://github.com/SiRanOvO/TinkerlandsQualityOfLife/releases/latest).
2. Put the ZIP in the `mods` folder of your Tinkerlands installation. **Do not extract it.** When upgrading, replace the previous QoL ZIP.
3. Launch the game and open **Mod Settings** from the title screen. GPS, Map Auto Explore, NPC Quest Refresh, Phoenix Mount Phasing, and Auto Pickup Range Adjustment are off by default.

If you used any of the legacy standalone mods, remove their old ZIPs as well. If the title screen reports a conflict, QoL pauses its features until you remove the conflicting pack and restart. The game’s singleplayer menu remains available. Waypoints keep their original item ID, and first-time setup can import your old Night Vision preference.

## Features

| Category | Feature | What it does |
| --- | --- | --- |
| Maps | **GPS** | NPC radar, boss portrait badges with directional arrows, map pins, death markers, and automatic walking. |
| Maps | **Map Auto Explore** | Reveals a region when you enter it. Disabling it does not hide areas you already explored. |
| Maps | **Movable Waypoints** | Dismantle ordinary waypoints with a tier-nine tool. Disabling this feature does not affect placing carried waypoints or using vanilla fast travel. |
| Gear | **Target Reforge** | Choose an affix at the blacksmith and reforge automatically until it rolls or you stop. |
| Combat | **[Perfect Pitch](#perfect-pitch)** | On by default in single-player. Play every beat with a 50% wider timing window. Rapid taps speed up slow instruments without slowing down faster ones. |
| Town | **Fisherman Table** | A regular Table satisfies the fisherman’s furniture requirement. Other housing requirements are unchanged. |
| Town | **Five Gift Amity** | Each accepted gift gives one fifth of maximum amity, regardless of gift preference. Existing amity is not reset. |
| Town | **NPC Quest Refresh** | Click the blue arrow below the abandon button to swap the current repeatable quest for another from the base-game pool. Progress on the replaced quest is cleared. |
| Town | **Restore Penguin Interest** | In singleplayer, earn the vanilla rate on your full vault balance. You can still collect only once per day. On by default. Turn it off to restore the 10 gold payout cap. |
| Travel | **Phoenix Mount Phasing** | In singleplayer, Day and Night Phoenix mounts can pass through obstacles other than walls. Water and webs do not slow them down. Both mounts accelerate and turn normally on Christmas Island ice and retain speed bonuses from paths. |
| Loot | **Auto Pickup Range Adjustment** | In singleplayer, click the backpack beside the minimap to cycle between the whole game view, within 1.5 tiles of the player, and no auto pickup. The mode is saved; disabling the feature in Mod Settings restores vanilla pickup. |
| Mobs | **Banner Range Adjustment** | On by default in single-player. A monster banner placed on the surface or in a cave on any island blocks matching natural spawns across the same save until you remove the last one. Statues are unaffected. Invasions and similar events use the original local banner range. |
| Codex | **Recipes Preview** | On by default. Shows faded icons in the Codex, island collection rewards and crafting stations. Reveals the names of locked Codex entries, recipes and Bard songs, plus discovery hints in the Codex. Turn it off to restore the original display. Unlock conditions stay the same. |
| Fuel | **Fuel Machine Chest Supply** | If the backpack cannot cover a connected statue's cost, the Fuel Machine checks all unlocked storage chests within three tiles, including regular, big, and Astral chests. The shared Astral inventory counts once. The machine uses only the Monster Fuel required if there is enough in total. On by default; can be turned off in Mod Settings. |
| Display | **Night Vision** | Toggle night vision beside the minimap. Your preference is saved automatically. Use the game's own toggle for cable visibility. |

The Windows drawing and chest-supply bridge verifies the running game build. It supports Steam public build `27515571` and leaves the original behavior intact on unmatched builds.

## Perfect Pitch

Equip an instrument and attack to start playing. Tap on every beat, including the ones you used to skip. The tempo stays the same, with more time to tap early or late. Hitting the same beat twice only grants the bonus once. Mistimed attacks and missed beats still carry their usual penalties.

Tap repeatedly to shorten the recovery of slow instruments, up to four attacks per second. Holding the attack button gives no extra speed. Instruments that already reach or exceed four attacks per second with your gear and buffs keep their full speed.

Treble Clef and Sunset Toccata no longer change the beat pattern. Treble Clef has no effect on its own. Sunset Toccata still affects how much Inspiration you gain and lose. With the Keytar, you can reach full Inspiration sooner, so watch out for explosions around you.

To restore the original rhythm, turn off **Perfect Pitch** under **Mod Settings → SiRan’s QoL** on the title screen.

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
