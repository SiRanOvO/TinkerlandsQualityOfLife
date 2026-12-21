# 构建与接入 / Build and integrate

The release uses Python 3 and an x64 Windows GCC toolchain (MinGW-w64).
Keep both `siranlib.py` and `src/siranlib.gml` in the source checkout. The latter supplies `QOL_Language` and `QOL_Hit` to the settings, discovery and GPS code. Both files are local snapshots so builds and installations work without a separate SiRanLib checkout or Mod.

The Windows build for Steam public 27515571 uses GCC 16.2.0. Run these commands from the repository root. The output filenames and linker options keep both embedded libraries reproducible with that toolchain.

```text
gcc -O3 -DNDEBUG -Wall -Wextra -shared -s "-Wl,--no-insert-timestamp,--image-base,0x28bd00000" native/qol_route.c native/qol_route_index.c -o route.dll
gcc -O3 -DNDEBUG -Wall -Wextra -shared -s "-Wl,--no-insert-timestamp,--image-base,0x28bc00000" native/qol_game_calls.c native/qol_preview.c native/qol_chest_fuel.c native/qol_chest_fuel_entry.S -o discovery.dll
python -B build.py --native-library route.dll --discovery-library discovery.dll
```

The result is `SiRans_QoL_<version>.zip`. Both Windows x64 libraries are embedded in that package. If the route library cannot be loaded, QoL uses its script planner. The visual and fuel bridge checks the running game and its original call targets before enabling the relevant hooks; unsupported executables keep native rendering and native fuel only. It does not edit the Steam game files. A script-only development build can be produced with `python -B build.py --candidate`. To build the independent settings test provider, add `--example`.

### Native smoke tests

```text
python -B tests/check_gps_native.py route.dll
python -B tests/check_gps_index.py route.dll
```

For settings integration, see the [Mod Settings API](SETTINGS_API.md). Source history and previous standalone modules are documented in [Project provenance](PROVENANCE.md).
