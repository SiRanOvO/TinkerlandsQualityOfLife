# 构建与接入 / Build and integrate

The release uses Python 3 and an x64 Windows GCC toolchain (MinGW-w64).
From the repository root:

```text
gcc -O3 -DNDEBUG -Wall -Wextra -shared -s native/qol_route.c native/qol_route_index.c -o qol_route.dll
python -B build.py --native-library qol_route.dll
```

The result is `SiRans_QoL_<version>.zip`. The Windows x64 route planner is embedded in that single package. If it cannot be loaded, QoL uses its script planner. A script-only development build can be produced with `python -B build.py --candidate`. To build the independent settings test provider, add `--example`.

Native smoke tests:

```text
python -B tests/check_gps_native.py qol_route.dll
python -B tests/check_gps_index.py qol_route.dll
```

For settings integration, see the [Mod Settings API](SETTINGS_API.md). Source history and previous standalone modules are documented in [Project provenance](PROVENANCE.md).
