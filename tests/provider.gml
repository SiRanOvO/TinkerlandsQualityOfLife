function QOLX_Read() {
    ini_open("qol_provider_example.ini");
    var _enabled = ini_read_real("demo", "visible", 0) != 0;
    ini_close();
    return _enabled;
}

function QOLX_Write(_enabled) {
    ini_open("qol_provider_example.ini");
    ini_write_real("demo", "visible", _enabled ? 1 : 0);
    ini_close();
}

OnModUpdate(function() {
    if (variable_global_exists("__QOLX_REGISTERED") || !variable_global_exists("__SIRAN_MOD_SETTINGS")) return;
    var _api = variable_global_get("__SIRAN_MOD_SETTINGS");
    if (_api.version != 1) return;
    var _option = {id: "visible", name: ["Example switch", "示例开关", "示例開關"],
        description: ["Writes to the example Mod's own file.", "保存到示例 Mod 自己的文件。", "儲存到示例 Mod 自己的檔案。"],
        read: QOLX_Read, write: QOLX_Write};
    var _provider = {id: "siran.settings_example", name: ["Example Mod", "示例 Mod", "示例 Mod"], options: [_option]};
    var _registered = _api.register(_provider);
    variable_global_set("__QOLX_REGISTERED", _registered);
});
