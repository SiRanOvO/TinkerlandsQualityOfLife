# Map Auto Explore

[简体中文](README.md) | English

Automatically reveal the map for each region you enter and save its explored state.

## Installation

1. Download `Map_Auto_Explore_1.1.2.zip` from [Releases](https://github.com/2686808092/TinkerlandsMapAutoExplore/releases/latest).
2. Place the ZIP in the Tinkerlands `mods` folder without extracting it, then restart the game.

## Usage

Enter a world after installing the mod. It waits until the current map is ready, then reveals the region. It also handles the regions you visit when entering caves or returning to the surface. No hotkey is required.

Version 1.1.1 fixes explored progress not being saved when the map was revealed. Use Target Reforge 1.0.1 or later when installing both mods.

## Build from source

Run `python build.py` from the repository root to generate the installable ZIP.

[Browse more Tinkerlands mods](https://github.com/2686808092/Tinkerlands-mods/blob/main/README.en.md)

## 1.1.2 update and verification

Adapted to the minimap API in standalone Tinkerlands Playtest v46353.45 (Steam Build 26971878). Handles the removed legacy save method and accepts transparent fog pixels with nonzero RGB.

Verified with copies of an existing world and character alongside the other installed mods: world entry, surface/cave transitions, surface recreation, native saving and menu reload. A separate game process verified the saved fog data from disk before the mod revealed the map again. All 2,880,000 pixels across eight fog snapshots were transparent; 85 language/coexistence assertions passed. Original saves, game files and installed packages stayed unchanged. See the [verification record](verification/playtest-26971878.json).

The native language loader still fails on missing mod language data, so the ten empty language JSON files remain included.
