// Fisherman Table 1.0.0 -- Tinkerlands native mod runtime.
// Change only the fisherman's large-table entry in the furniture requirements.
// The native housing check reads this database field.

function QOL_FT_Restore() {
    if (!variable_global_exists("__QoLFishermanPatch")) return;
    var _patch = variable_global_get("__QoLFishermanPatch");
    if (is_undefined(_patch)) return;
    var _db = variable_global_get("__DB_NPC");
    var _row = _db[E_NPCS.fisherman];
    if (_row[E_NPC_DATA.furniture_required] == _patch.replacement) {
        _row[E_NPC_DATA.furniture_required] = _patch.original;
        _db[E_NPCS.fisherman] = _row;
        variable_global_set("__DB_NPC", _db);
    }
    variable_global_set("__QoLFishermanPatch", undefined);
}

function QOL_FT_Apply() {
    if (!variable_global_exists("__DB_NPC")) return false;
    var _db = variable_global_get("__DB_NPC");
    var _npc = E_NPCS.fisherman;
    var _field = E_NPC_DATA.furniture_required;
    if (!is_array(_db) || _npc >= array_length(_db)) return false;
    var _row = _db[_npc];
    if (!is_array(_row) || _field >= array_length(_row)) return false;
    var _required = _row[_field];
    if (!is_array(_required)) return false;

    var _changed = false;
    var _hasTable = false;
    for (var _i = 0; _i < array_length(_required); _i++) {
        var _group = _required[_i];
        if (!is_array(_group)) return false;
        for (var _j = 0; _j < array_length(_group); _j++) {
            var _entry = _group[_j];
            if (_entry == E_INTERACTABLES.table_big_01) _changed = true;
            if (_entry == E_INTERACTABLES.table) _hasTable = true;
        }
    }
    // Language loading rebuilds the NPC database. Check the two requirement
    // entries each frame, allocating replacement arrays only after a reset.
    if (!_changed) return _hasTable;
    var _replacement = [];
    for (var _i = 0; _i < array_length(_required); _i++) {
        var _group = _required[_i];
        var _newGroup = [];
        for (var _j = 0; _j < array_length(_group); _j++) {
            var _entry = _group[_j];
            if (_entry == E_INTERACTABLES.table_big_01) _entry = E_INTERACTABLES.table;
            array_push(_newGroup, _entry);
        }
        array_push(_replacement, _newGroup);
    }
    variable_global_set("__QoLFishermanPatch", {original: _required, replacement: _replacement});
    _row[_field] = _replacement;
    _db[_npc] = _row;
    variable_global_set("__DB_NPC", _db);
    return true;
}

OnModUpdate(function() {
    if (QOL_Enabled("fisherman_table")) QOL_FT_Apply();
    else QOL_FT_Restore();
});
