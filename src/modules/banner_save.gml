function QOL_MB_FindSaveTag(_source, _from, _tag) {
    var _len = string_length(_tag);
    var _limit = buffer_get_size(_source) - _len;
    for (var _i = _from; _i < _limit; _i++) {
        if (buffer_peek(_source, _i, buffer_u8) != 64) continue;
        var _j = 1;
        while (_j < _len && buffer_peek(_source, _i + _j, buffer_u8) == ord(string_char_at(_tag, _j + 1))) _j++;
        if (_j == _len && buffer_peek(_source, _i + _len, buffer_u8) == 0) return _i + _len + 1;
    }
    return -1;
}

function QOL_MB_SaveBinary(_source) {
    if (@GPS_NATIVE_ENABLED@) {
        if (QOL_GPS_NativeFunction() >= 0) {
            var _index = variable_global_get("__QOLNativeIndex");
            var _address = QOL_GPS_NativeAddress(_index, _source);
            return external_call(_index.bannerSaveBinary, _address, buffer_get_size(_source));
        }
    }
    var _end = buffer_get_size(_source) - 6;
    if (_end < 0 || buffer_peek(_source, _end, buffer_string) != "@END@") return -1;
    var _basic = QOL_MB_FindSaveTag(_source, 0, "@BASIC_DATA@");
    if (_basic == -1) return -1;
    var _version = buffer_peek(_source, _basic, buffer_string);
    if (_version != "28" && _version != "30") return -1;
    var _structs = QOL_MB_FindSaveTag(_source, _basic, "@STRUCTS@");
    return _structs == -1 ? -1 : QOL_MB_FindSaveTag(_source, _structs, "@BINARY@");
}

function QOL_MB_SaveSection(_source, _position, _end, _unpack) {
    if (_position + 8 > _end) return undefined;
    var _bytes = buffer_peek(_source, _position, buffer_u32);
    var _parts = buffer_peek(_source, _position + 4, buffer_u32);
    _position += 8;
    // The verified saves pack zlib chunks containing at most 256 KiB of uncompressed data.
    if (_parts != ceil(_bytes / 262144)) return undefined;
    var _chunks = [];
    for (var _n = 0; _n < _parts; _n++) {
        if (_position + 4 > _end) return undefined;
        var _length = buffer_peek(_source, _position, buffer_u32);
        _position += 4;
        if (_length == 0 || _position + _length > _end) return undefined;
        if (_unpack) array_push(_chunks, [_position, _length]);
        _position += _length;
    }
    return {next: _position, bytes: _bytes, chunks: _chunks};
}

function QOL_MB_ScanSavedIds(_catalog, _source, _section, _banned, _scan) {
    if (_section.bytes == 0 || _section.bytes mod 2 != 0) return false;
    var _remaining = _section.bytes;
    for (var _n = 0; _n < array_length(_section.chunks); _n++) {
        var _part = _section.chunks[_n];
        var _packed = buffer_create(_part[1], buffer_fixed, 1);
        buffer_copy(_source, _part[0], _part[1], _packed, 0);
        var _ids = buffer_decompress(_packed);
        buffer_delete(_packed);
        if (!buffer_exists(_ids)) return false;
        var _bytes = buffer_get_size(_ids);
        if (_bytes != min(262144, _remaining)) { buffer_delete(_ids); return false; }
        QOL_MB_Accumulate(_catalog, _ids, _bytes div 2, _banned, _scan);
        buffer_delete(_ids);
        _remaining -= _bytes;
    }
    return _remaining == 0;
}

function QOL_MB_ReadSavedIsland(_s, _source) {
    var _position = QOL_MB_SaveBinary(_source), _end = buffer_get_size(_source) - 6;
    if (_position == -1) return undefined;
    var _block = 0, _targets = [];
    // Verified v28/v30 layout: 17 buffers per region; slot 13 is the u16 interactable ID grid.
    while (_position < _end) {
        var _region = _block div 17;
        var _target = (_region == 0 || _region == 2) && (_block mod 17 == 13);
        var _section = QOL_MB_SaveSection(_source, _position, _end, _target);
        if (is_undefined(_section)) return undefined;
        if (_target) array_push(_targets, _section);
        _position = _section.next;
        _block++;
    }
    if (_block mod 17 != 0 || array_length(_targets) == 0) return undefined;
    var _banned = {}, _catalog = _s.catalog, _scan = QOL_MB_BeginCount(_catalog);
    // Section chunks accumulate into one histogram; interpret the sparse banner keys once per island.
    for (var _n = 0; _n < array_length(_targets); _n++) {
        if (QOL_MB_ScanSavedIds(_catalog, _source, _targets[_n], _banned, _scan)) continue;
        if (!is_undefined(_scan)) buffer_delete(_scan.counts);
        return undefined;
    }
    QOL_MB_FinishCount(_catalog, _scan, _banned);
    return _banned;
}

function QOL_MB_SaveScope(_s, _world) {
    var _info = variable_global_get("__LOAD_INFORMATION");
    var _path = string_replace_all(_info.world, "\\", "/");
    var _loadedFile = filename_ext(_path) == ".tsav";
    var _root = "worlds/" + _info.mainIslandName + "/";
    if (_loadedFile) _root = filename_dir(_path);
    else if (_s.slot == _info.mainIslandName && _s.root != "") _root = _s.root;
    if (string_char_at(_root, string_length(_root)) != "/") _root += "/";
    var _file = _loadedFile ? filename_name(_path) : _world.name + ".tsav";
    if (_world.islandID == 0 && !_world.isRandomIsland) _file = "main.tsav";
    return {root: _root, slot: _info.mainIslandName, liveFile: string_lower(_file)};
}

function QOL_MB_MergeBanned(_into, _from) {
    var _names = variable_struct_get_names(_from);
    for (var _n = 0; _n < array_length(_names); _n++) variable_struct_set(_into, _names[_n], true);
}

function QOL_MB_ReadOtherIslands(_s, _scope) {
    var _files = [];
    var _entry = file_find_first(_scope.root + "*.tsav", 0);
    while (_entry != "") {
        var _name = filename_name(_entry);
        var _lower = string_lower(_name);
        if (_lower != _scope.liveFile && (_lower == "main.tsav" || string_pos("randomisland", _lower) == 1)
            && string_pos("_bk", _lower) == 0) array_push(_files, _name);
        _entry = file_find_next();
    }
    file_find_close();

    var _banned = {};
    for (var _n = 0; _n < array_length(_files); _n++) {
        var _source = buffer_load(_scope.root + _files[_n]);
        if (!buffer_exists(_source)) continue;
        var _from = QOL_MB_ReadSavedIsland(_s, _source);
        buffer_delete(_source);
        if (is_undefined(_from)) show_debug_message("QoL World Banners: unsupported island save " + _files[_n]);
        else QOL_MB_MergeBanned(_banned, _from);
    }
    return _banned;
}
