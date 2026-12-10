// Native marker edits are overlays. Keep the original world/teleport registry intact.
function QOL_GPS_NativeKey(_m) {
    return string(_m.region) + "|" + string_format(_m.i, 0, 6) + "|" + string_format(_m.j, 0, 6) + "|" + sprite_get_name(_m.icon);
}

function QOL_GPS_NativeEdit(_s, _key, _create = false) {
    if (!_create && array_length(_s.nativeEdits) == 0) return undefined;
    if (is_undefined(_s.editLookup)) {
        _s.editLookup = {};
        for (var _i = 0; _i < array_length(_s.nativeEdits); _i++) {
            var _saved = _s.nativeEdits[_i];
            if (!variable_struct_exists(_s.editLookup, _saved.key)) variable_struct_set(_s.editLookup, _saved.key, _saved);
        }
    }
    var _edit = variable_struct_get(_s.editLookup, _key);
    if (!is_undefined(_edit) || !_create) return _edit;
    _edit = {key: _key, name: "", hidden: false};
    array_push(_s.nativeEdits, _edit);
    variable_struct_set(_s.editLookup, _key, _edit);
    return _edit;
}

function QOL_GPS_OrdinaryMarker(_t) {
    return !is_undefined(_t) && (_t.category == 3 || (_t.category == 4 && !_t.marker.teleportable));
}

function QOL_GPS_NativeVisible(_s, _marker, _edit) {
    if (_marker.teleportable) return true;
    return _s.filters[1] && (is_undefined(_edit) || !_edit.hidden);
}

function QOL_GPS_Label(_t) {
    if (_t.category == 3) return _t.name == "" ? QOL_GPS_PinName(_t.kind) : _t.name;
    if (_t.category == 4) {
        var _edit = QOL_GPS_NativeEdit(QOL_GPS_State(), _t.key);
        return !is_undefined(_edit) && _edit.name != "" ? _edit.name : _t.marker.name;
    }
    return QOL_GPS_TargetName(_t);
}

function QOL_GPS_RenameSelected(_s) {
    if (_s.storageError || is_undefined(_s.selected) || _s.selected.category < 3) return;
    var _target = _s.selected;
    var _create = method(undefined, asset_get_index("create_text_input"));
    _create(QOL_GPS_Label(_target), function(_data) {
        var _s = QOL_GPS_State();
        if (_s.scope != _data.scope || _s.storageError) return;
        var _name = string_trim(_data.text);
        if (_data.death) {
            var _death = QOL_GPS_DeathPin(_s);
            if (is_undefined(_death) || _death.uid != _data.uid) return;
            _death.name = _name;
            _s.markerRevision++;
            if (!is_undefined(_s.selected) && _s.selected.uid == _death.uid) _s.selected.name = _name;
        } else if (_data.category == 3) {
            for (var _i = 0; _i < array_length(_s.pins); _i++) if (_s.pins[_i].uid == _data.uid) {
                _s.pins[_i].name = _name;
                if (!is_undefined(_s.selected) && _s.selected.category == 3 && _s.selected.uid == _data.uid) _s.selected.name = _name;
                break;
            }
        } else {
            var _edit = QOL_GPS_NativeEdit(_s, _data.key, true);
            _edit.name = _name;
        }
        _s.nameLocale = -1;
        if (!_data.death) QOL_GPS_SavePins(_s);
        _s.targets = QOL_GPS_Targets(_s);
    }, {scope: _s.scope, category: _target.category, uid: _target.uid, death: QOL_GPS_IsDeathPin(_target),
        key: _target.category == 4 ? _target.key : ""});
    var _editor = instance_find(asset_get_index("objGUITextInput"), 0);
    if (instance_exists(_editor)) _editor.maxLength = 40;
}

function QOL_GPS_RestoreRegistry(_s) {
    if (is_undefined(_s.originalMarkers)) return;
    variable_global_set("WORLD_MINIMAP_MARKERS", _s.originalMarkers);
    _s.originalMarkers = undefined;
}

function QOL_GPS_EnsureNames(_s) {
    var _locale = variable_global_get("__LANG_ENUM");
    if (_s.nameLocale == _locale) return;
    var _text = "";
    for (var _i = 0; _i < array_length(_s.pins); _i++) _text += _s.pins[_i].name;
    for (var _i = 0; _i < array_length(_s.nativeEdits); _i++) _text += _s.nativeEdits[_i].name;
    var _death = QOL_GPS_DeathPin(_s);
    if (!is_undefined(_death)) _text += _death.name;
    var _ensure = method(undefined, asset_get_index("font_ttf_ensure"));
    _ensure(_text, variable_global_get("__FONTS").normalString);
    _s.nameLocale = _locale;
}

OnModDrawGUI(function() {
    var _s = QOL_GPS_State();
    if (_s.visible) QOL_GPS_EnsureNames(_s);
    if (!_s.visible || (_s.filters[1] && array_length(_s.nativeEdits) == 0)) return;
    var _original = variable_global_get("WORLD_MINIMAP_MARKERS"), _display = [];
    _s.originalMarkers = _original;
    for (var _i = 0; _i < array_length(_original); _i++) {
        var _m = _original[_i], _edit = QOL_GPS_NativeEdit(_s, QOL_GPS_NativeKey(_m));
        if (!QOL_GPS_NativeVisible(_s, _m, _edit)) continue;
        if (is_undefined(_edit)) { array_push(_display, _m); continue; }
        var _copy = {}, _keys = variable_struct_get_names(_m);
        for (var _n = 0; _n < array_length(_keys); _n++) variable_struct_set(_copy, _keys[_n], variable_struct_get(_m, _keys[_n]));
        if (!_m.teleportable && variable_struct_exists(_edit, "x")) {
            _copy.i = _edit.x / 16;
            _copy.j = _edit.y / 16;
        }
        if (_edit.name != "") {
            _copy.name = _edit.name;
            if (variable_struct_exists(_copy, "langKey")) variable_struct_remove(_copy, "langKey");
        }
        array_push(_display, _copy);
    }
    variable_global_set("WORLD_MINIMAP_MARKERS", _display);
});

OnModDrawGUIEnd(function() { QOL_GPS_RestoreRegistry(QOL_GPS_State()); });
