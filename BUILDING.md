# 构建与接入 / Build and integrate

The release uses Python 3 and an x64 Windows GCC toolchain (MinGW-w64).
Keep both `siranlib.py` and `src/siranlib.gml` in the source checkout. The latter supplies `QOL_Language` and `QOL_Hit` to the settings, discovery and GPS code. Both files are local snapshots so builds and installations work without a separate SiRanLib checkout or Mod.

From the repository root:

```text
gcc -O3 -DNDEBUG -Wall -Wextra -shared -s native/qol_route.c native/qol_route_index.c -o qol_route.dll
gcc -O3 -DNDEBUG -Wall -Wextra -shared -s native/qol_game_calls.c native/qol_preview.c native/qol_chest_fuel.c native/qol_chest_fuel_entry.S -o qol_discovery.dll
python -B build.py --native-library qol_route.dll --discovery-library qol_discovery.dll
```

The result is `SiRans_QoL_<version>.zip`. Both Windows x64 libraries are embedded in that package. If the route library cannot be loaded, QoL uses its script planner. The visual and fuel bridge checks the running game and its original call targets before enabling the relevant hooks; unsupported executables keep native rendering and native fuel only. It does not edit the Steam game files. A script-only development build can be produced with `python -B build.py --candidate`. To build the independent settings test provider, add `--example`.

Native smoke tests:

```text
python -B tests/check_gps_native.py qol_route.dll
python -B tests/check_gps_index.py qol_route.dll
```

For settings integration, see the [Mod Settings API](SETTINGS_API.md). Source history and previous standalone modules are documented in [Project provenance](PROVENANCE.md).
