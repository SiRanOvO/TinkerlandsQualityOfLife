# Mod Settings API v1

`SiRan's Quality of Life Updates` (SiRan's QoL) exposes the optional global `__SIRAN_MOD_SETTINGS` for Tinkerlands GML mods. It gives independently installed mods a tab in **Mod Settings**. Your mod owns its settings and gameplay; the host only renders the switches and calls your read/write functions. No ZIP hot reload is supported: restart the game after adding, removing, or replacing a mod ZIP.

## Register once when available

During `OnModUpdate`, check that the global exists and its `version` equals `1`, then call `register(provider)`. Keep your ordinary behavior when the API is unavailable. Registration returns `true` on success and `false` for a rejected or duplicate provider. Stop attempting registration after making the call, and use a stable, namespaced provider ID (for example `author.mod_name`). A full runnable example is in [tests/provider.gml](tests/provider.gml).

| Field | Meaning |
| --- | --- |
| `provider.id` | Stable unique string for the mod, not the name shown to players. |
| `provider.name` | Three strings in API v1 order: English, Simplified Chinese, and the legacy Traditional Chinese slot. |
| `provider.shortName` | Optional three-string array in the same order. Supply a compact tab label; leave a locale's entry empty to use the first three words of the full name. The tab trims to fit its available width, including names without spaces. |
| `provider.options` | Nonempty array of switches. Each switch has a unique string `id` within the provider and three-string arrays `name` and `description` in the same language order. Descriptions appear on hover or after keyboard/controller focus dwell. |
| `option.read` | Named GML function taking no arguments and returning the current Boolean value. |
| `option.write` | Named GML function taking the new Boolean value and saving it in your mod's own configuration. The host reads the value back for display. |

QoL 1.1.0 displays the Simplified Chinese slot for both Chinese game locales and the English slot for every other locale. API v1 still accepts three strings. Repeat the Simplified Chinese value in the third slot when supplying a new translation. For an untranslated name, use the same string in all three slots. Mods appear as separate tabs, with up to four tabs per page. When a mod registers more than six options, players can scroll with the mouse wheel over the list or move keyboard/controller focus beyond the visible rows. Neither action changes the selected Mod tab. No extra API field or callback is needed.

To build the isolated example package as well as the host candidate, run `python build.py --example`. The example is a separate ZIP, not part of the QoL package.

## Optional integer rows (QoL 1.6.0+)

API version stays `1`. Before including integer rows, require `variable_struct_get(api, "integerOptions") == true`. Hosts without this capability only support switches. An integer row adds `kind: "integer"` and requires an inclusive integer `minimum`. The inclusive `maximum` defaults to **100** if omitted; supply an integer greater than `minimum` (for example, `maximum: 250`) to set a different upper limit. Explicit ranges work as before.

The row's `read` returns the current integer and `write` receives the requested integer. The host shows the value beside the game's native slider. Dragging previews a value; releasing sends one integer to the provider and reads back what it accepted. On wide ranges, the slider gives more space to smaller values without limiting the range. When keyboard/controller focus is on the row, Left and Right still adjust by one. A row with no `kind` is still a Boolean switch.
