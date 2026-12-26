// Native drawing and fuel hooks are optional on other engines and platforms.
function QOL_DiscoveryNativeLibrary() {
    if (!@QOL_DISCOVERY_NATIVE@ || environment_get_variable("OS") != "Windows_NT") return "";
    var _local = environment_get_variable("LOCALAPPDATA");
    if (_local == "") return "";
    var _directory = _local + "/SiRansQoL";
    if (!directory_exists(_directory)) directory_create(_directory);
    var _file = _directory + "/@QOL_DISCOVERY_DLL@";
    if (!file_exists(_file)) {
        var _binary = buffer_base64_decode("@QOL_DISCOVERY_BINARY@");
        buffer_save(_binary, _file);
        buffer_delete(_binary);
    }
    if (!file_exists(_file)) return "";
    var _binary = buffer_load(_file);
    var _digest = string_lower(buffer_sha1(_binary, 0, buffer_get_size(_binary)));
    buffer_delete(_binary);
    if (_digest != "@QOL_DISCOVERY_SHA1@") return "";
    return _file;
}

OnModLoad(function() {
    global.__QOL_DiscoveryNative = {preview: -1, names: -1, clues: -1, fuel: -1,
        lastPreview: undefined, lastNames: undefined, lastClues: undefined, lastFuel: undefined};
    var _s = global.__QOL_DiscoveryNative;
    var _file = QOL_DiscoveryNativeLibrary();
    if (_file != "") {
        _s.preview = external_define(_file, "qol_preview_enabled", dll_cdecl, ty_real, 1, ty_real);
        _s.names = external_define(_file, "qol_codex_names_enabled", dll_cdecl, ty_real, 1, ty_real);
        _s.clues = external_define(_file, "qol_codex_clues_enabled", dll_cdecl, ty_real, 1, ty_real);
        _s.fuel = external_define(_file, "qol_chest_fuel_enabled", dll_cdecl, ty_real, 1, ty_real);
    }
});

OnModUpdate(function() {
    var _s = global.__QOL_DiscoveryNative;
    var _on = QOL_Enabled("recipes_preview");
    if (_s.preview != -1 && _s.lastPreview != _on) {
        _s.lastPreview = _on;
        if (external_call(_s.preview, _on) < 0) {
            _s.preview = -1;
            show_debug_message("QoL: undiscovered preview draw calls do not match this game build.");
        }
    }
    if (_s.names != -1 && _s.lastNames != _on) {
        _s.lastNames = _on;
        if (external_call(_s.names, _on) < 0) {
            _s.names = -1;
            show_debug_message("QoL: Codex title draw calls do not match this game build.");
        }
    }
    if (_s.clues != -1 && _s.lastClues != _on) {
        _s.lastClues = _on;
        if (external_call(_s.clues, _on) < 0) {
            _s.clues = -1;
            show_debug_message("QoL: Codex locked detail draw calls do not match this game build.");
        }
    }
    var _fuel = QOL_Enabled("chest_monster_fuel") && variable_global_exists("__QOL_ChestFuelPay");
    if (_s.fuel != -1 && _s.lastFuel != _fuel) {
        _s.lastFuel = _fuel;
        if (external_call(_s.fuel, _fuel) < 0) {
            _s.fuel = -1;
            show_debug_message("QoL: fuel machine calls do not match this game build.");
        }
    }
});
