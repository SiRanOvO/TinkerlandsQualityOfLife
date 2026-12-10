// NPCs are the only automatic entity markers on the map.
function QOL_GPS_MinimapView() {
    var _z = GUI_SCALE, _gw = display_get_gui_width();
    var _size = WORLD.regions[MY_PLAYER.netRegion];
    var _cx = _size.width <= 92 ? _size.width / 2 : clamp(MY_PLAYER.x / TILE_SIZE, 46, _size.width - 46);
    var _cy = _size.height <= 60 ? _size.height / 2 : clamp(MY_PLAYER.y / TILE_SIZE, 30, _size.height - 30);
    // The native HUD map uses GUI_SCALE, independently of the expanded map zoom.
    // Terrain projection is also covered by check_live_map_frames.py.
    return {x: _gw - (58 + _cx) * _z, y: (41 - _cy) * _z, scale: _z,
        left: _gw - 104 * _z, right: _gw - 12 * _z, top: 11 * _z, bottom: 71 * _z};
}

function QOL_GPS_Scan(_s) {
    _s.entities = [];
    var _region = MY_PLAYER.netRegion;
    var _object = asset_get_index("objNPC"), _count = instance_number(_object);
    for (var _i = 0; _i < _count; _i++) {
        var _inst = instance_find(_object, _i);
        if (_inst.netRegion != _region || !_inst.visible || _inst.hp <= 0) continue;
        array_push(_s.entities, {inst: _inst, category: 0, id: _inst.npcID, region: _region, uid: -1,
            x: _inst.x, y: _inst.y, sprite: -1, label: "", locale: -1, npcRow: undefined});
    }
}

function QOL_GPS_Explored(_x, _y) {
    var _region = MY_PLAYER.netRegion;
    var _size = WORLD.regions[_region];
    var _i = floor(_x / TILE_SIZE), _j = floor(_y / TILE_SIZE);
    if (_i < 0 || _j < 0 || _i >= _size.width || _j >= _size.height) return false;
    // The explored-area buffer stores an opaque fog pixel until that tile is revealed.
    var _fog = MINIMAP.bufferExplored[_region];
    return (buffer_peek(_fog, (_j * _size.width + _i) * 4, buffer_u32) >> 24) == 0;
}

function QOL_GPS_TargetName(_target) {
    switch (_target.category) {
        case 0:
            var _npcName = method(undefined, asset_get_index("npc_get_name"));
            return _npcName(_target.id);
        case 3:
        case 4:
            return QOL_GPS_Label(_target);
    }
}

function QOL_GPS_PinTarget(_pin) {
    return {inst: noone, category: 3, kind: _pin.kind, name: _pin.name, x: _pin.x, y: _pin.y,
        sprite: QOL_GPS_PinSprite(_pin.kind), label: _pin.name == "" ? QOL_GPS_PinName(_pin.kind) : _pin.name,
        region: _pin.region, uid: _pin.uid};
}

// Native structs can be edited in place; array identity alone does not cover a marker edit.
function QOL_GPS_SameNativeMarkers(_view, _markers) {
    var _count = array_length(_markers);
    if (array_length(_view) != _count) return false;
    for (var _i = 0; _i < _count; _i++) {
        var _old = _view[_i], _m = _markers[_i];
        if (_old[0] != _m || _old[1] != _m.i || _old[2] != _m.j || _old[3] != _m.icon
            || _old[4] != _m.name || _old[5] != _m.region || _old[6] != _m.teleportable) return false;
    }
    return true;
}

function QOL_GPS_FixedTargets(_s, _region, _locale) {
    var _markers = variable_global_get("WORLD_MINIMAP_MARKERS"), _cache = _s.fixedTargets;
    var _filter = _s.filters[1], _pinCount = array_length(_s.pins);
    if (!is_undefined(_cache) && _cache.revision == _s.markerRevision && _cache.locale == _locale
        && _cache.region == _region && _cache.filter == _filter && _cache.pins == _s.pins && _cache.pinCount == _pinCount
        && QOL_GPS_SameNativeMarkers(_cache.native, _markers)) return _cache.targets;

    var _targets = [], _view = [], _count = array_length(_markers);
    for (var _i = 0; _i < _count; _i++) {
        var _m = _markers[_i];
        array_push(_view, [_m, _m.i, _m.j, _m.icon, _m.name, _m.region, _m.teleportable]);
        if (_m.region != _region || (!_filter && !_m.teleportable)) continue;
        var _key = QOL_GPS_NativeKey(_m), _edit = QOL_GPS_NativeEdit(_s, _key);
        if (!QOL_GPS_NativeVisible(_s, _m, _edit)) continue;
        var _moved = !_m.teleportable && !is_undefined(_edit) && variable_struct_exists(_edit, "x");
        array_push(_targets, {inst: noone, category: 4, key: _key, marker: _m, x: _moved ? _edit.x : _m.i * 16, y: _moved ? _edit.y : _m.j * 16,
            sprite: _m.icon, label: is_undefined(_edit) || _edit.name == "" ? _m.name : _edit.name, region: _region, uid: -1});
    }
    if (_filter) {
        for (var _i = 0; _i < _pinCount; _i++) {
            var _pin = _s.pins[_i];
            if (_pin.region == _region) array_push(_targets, QOL_GPS_PinTarget(_pin));
        }
        var _death = QOL_GPS_DeathPin(_s);
        if (!is_undefined(_death) && _death.region == _region) array_push(_targets, QOL_GPS_PinTarget(_death));
    }
    _s.fixedTargets = {revision: _s.markerRevision, region: _region, locale: _locale, filter: _filter,
        pins: _s.pins, pinCount: _pinCount, native: _view, targets: _targets};
    return _targets;
}

function QOL_GPS_Targets(_s) {
    var _region = MY_PLAYER.netRegion, _locale = variable_global_get("__LANG_ENUM");
    var _fixed = QOL_GPS_FixedTargets(_s, _region, _locale);
    if (!_s.filters[0] || array_length(_s.entities) == 0) return _fixed;

    var _targets = [], _fields = variable_global_get("__STR_E_NPC_DATA"), _npcs = variable_global_get("__DB_NPC");
    var _size = WORLD.regions[_region], _fog = MINIMAP.bufferExplored[_region];
    var _npcName = method(undefined, asset_get_index("npc_get_name"));
    var _count = array_length(_s.entities);
    for (var _i = 0; _i < _count; _i++) {
        var _entity = _s.entities[_i], _inst = _entity.inst;
        if (!instance_exists(_inst) || _inst.netRegion != _region || !_inst.visible || _inst.hp <= 0) continue;
        var _x = _inst.x, _y = _inst.y;
        var _col = floor(_x / TILE_SIZE), _row = floor(_y / TILE_SIZE);
        if (_col < 0 || _row < 0 || _col >= _size.width || _row >= _size.height
            || (buffer_peek(_fog, (_row * _size.width + _col) * 4, buffer_u32) >> 24) != 0) continue;
        var _record = _npcs[_entity.id];
        if (_entity.locale != _locale || _record != _entity.npcRow) {
            _entity.sprite = _record[_fields.portrait];
            _entity.label = _npcName(_entity.id);
            _entity.npcRow = _record;
            _entity.locale = _locale;
        }
        _entity.x = _x; _entity.y = _y;
        array_push(_targets, _entity);
    }
    if (array_length(_targets) == 0) return _fixed;
    if (array_length(_fixed) > 0) array_copy(_targets, array_length(_targets), _fixed, 0, array_length(_fixed));
    return _targets;
}

// Entity draw coordinates are ground anchors, with the sprite origin near the feet.
function QOL_GPS_VisualCenter(_entity) {
    var _sprite = _entity.spriteIndex;
    var _offsetX = (sprite_get_width(_sprite) / 2 - sprite_get_xoffset(_sprite)) * _entity.xScale;
    var _offsetY = (sprite_get_height(_sprite) / 2 - sprite_get_yoffset(_sprite)) * _entity.yScale;
    var _jump = 0;
    if (_entity.onJumping) {
        var _t = clamp(_entity.jumpPosition, 0, 1);
        _jump = 4 * _entity.jumpHeight * _t * (1 - _t);
    }
    return {x: _entity.drawX + _offsetX + _entity.shakeX,
        y: _entity.drawY + _offsetY - _entity.height - _jump + _entity.shakeY};
}

// Combat cues are independent of map exploration and mark only active native bosses.
function QOL_GPS_BossCursors() {
    var _result = [], _p = MY_PLAYER, _z = GUI_SCALE;
    var _object = asset_get_index("objMob"), _db = variable_global_get("__DB_MOB");
    var _fields = variable_global_get("__STR_E_MOB_DATA");
    var _center = QOL_GPS_VisualCenter(_p);
    var _px = (_center.x - CAMERA_X) * _z, _py = (_center.y - CAMERA_Y) * _z;
    for (var _i = 0; _i < instance_number(_object); _i++) {
        var _mob = instance_find(_object, _i);
        if (_mob.netRegion != _p.netRegion || !_mob.visible || _mob.hp <= 0) continue;
        var _row = _db[_mob.mobID];
        if (!_row[_fields.boss]) continue;
        var _target = QOL_GPS_VisualCenter(_mob);
        var _distance = point_distance(_center.x, _center.y, _target.x, _target.y);
        if (_distance < 44) continue;
        var _angle = point_direction(_center.x, _center.y, _target.x, _target.y);
        var _near = clamp(1 - (_distance - 80) / 1000, 0, 1);
        var _icon = _row[_fields.icon];
        if (is_undefined(_icon) || _icon < 0) _icon = _row[_fields.sprite_idle];
        var _radius = min(63, _distance * 0.75);
        var _headRadius = _radius - 18;
        array_push(_result, {inst: _mob, angle: _angle,
            x: _px + lengthdir_x(_radius * _z, _angle), y: _py + lengthdir_y(_radius * _z, _angle),
            headX: _px + lengthdir_x(_headRadius * _z, _angle), headY: _py + lengthdir_y(_headRadius * _z, _angle),
            sprite: _icon, size: lerp(12, 20, _near) * _z, alpha: lerp(0.5, 0.98, _near)});
    }
    return _result;
}
