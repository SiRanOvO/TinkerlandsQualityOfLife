// Generated from SiRanLib/src/ui.gml. Native actions are selected by the caller.
function QOL_Language() {
    var _language = variable_global_get("__ALL_LANGS__")[variable_global_get("__LANG_ENUM")];
    return (_language == "chinese_simplified" || _language == "chinese_traditional") ? 1 : 0;
}

// Half-open bounds keep adjacent slots from sharing the same click.
function QOL_Hit(_r, _x, _y) {
    return _x >= _r.x && _x < _r.x + _r.w && _y >= _r.y && _y < _r.y + _r.h;
}

function QOL_ClearActions(_keys) {
    for (var _i = 0; _i < array_length(_keys); _i++) {
        if (variable_global_exists(_keys[_i])) variable_global_set(_keys[_i], false);
    }
}
