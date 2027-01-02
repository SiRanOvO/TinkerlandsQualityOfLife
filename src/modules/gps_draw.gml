function QOL_GPS_Icon(_s, _sprite, _x, _y, _size, _colour) {
    var _icons = _s.iconGeometry, _key = string(_sprite);
    var _icon = variable_struct_get(_icons, _key);
    if (is_undefined(_icon)) {
        var _w = sprite_get_width(_sprite), _h = sprite_get_height(_sprite);
        _icon = {size: max(_w, _h), dx: sprite_get_xoffset(_sprite) - _w / 2, dy: sprite_get_yoffset(_sprite) - _h / 2};
        variable_struct_set(_icons, _key, _icon);
    }
    var _scale = _size / _icon.size;
    _x += _icon.dx * _scale;
    _y += _icon.dy * _scale;
    draw_sprite_ext(_sprite, 0, _x + 1, _y + 1, _scale, _scale, 0, c_black, 0.8);
    draw_sprite_ext(_sprite, 0, _x, _y, _scale, _scale, 0, _colour, 1);
}

function QOL_GPS_Panel(_s) {
    var _l = _s.layout, _z = _l.z;
    if (!_l.open) return;
    var _container = QOL_Model().entryButton.data.containerSprite;
    GUI.DrawContainer(_l.x, _l.y, _l.w, _l.h, _container, _z, false);
    GUI.DrawText(_l.x + 9 * _z, _l.y + 13 * _z, "GPS", 4, c_yellow, 1, 1.25 * _z);
    var _labels = QOL_Language() == 1 ? ["NPC", "普通标记"] : ["NPCs", "Map pins"];
    if (!is_undefined(_l.popup)) {
        var _p = _l.popup;
        GUI.DrawContainer(_p.x, _p.y, _p.w, _p.h, _container, _z, false);
    }
    for (var _i = 0; _i < array_length(_l.controls); _i++) {
        var _c = _l.controls[_i], _hot = _s.hover == _i, _colour = _hot ? c_yellow : c_white;
        var _cx = _c.x + _c.w / 2, _cy = _c.y + _c.h / 2;
        switch (_c.kind) {
            case "filter":
                var _on = _s.filters[_c.index];
                var _value = QOL_GPS_Text(_on ? "ON" : "OFF", _on ? "开" : "关");
                GUI.DrawText(_c.x, _cy, _labels[_c.index], 4, _colour, 1, _z);
                GUI.DrawText(_c.x + _c.w, _cy, _value, 6,
                    _on ? c_yellow : c_gray, 1, _z);
                break;
            case "kind":
                if (_s.kind == _c.index) QOL_Box(_c.x, _c.y, _c.w, _c.h, make_color_rgb(100, 83, 122));
                QOL_GPS_Icon(_s, _s.pinSprites[_c.index], _cx, _cy, 14 * _z, _colour);
                break;
            case "rename":
            case "delete":
                var _text = _c.kind == "rename" ? QOL_GPS_Text("Rename", "修改名称") : QOL_GPS_Text("Delete map icon", "删除地图图标");
                if (_hot) QOL_Box(_c.x, _c.y, _c.w, _c.h, make_color_rgb(75, 63, 108));
                GUI.DrawText(_c.x + 3 * _z, _cy, _text, 4, c_white, 1, _z);
                break;
        }
    }
}

function QOL_GPS_DrawTargets(_s) {
    var _z = GUI_SCALE, _full = _s.full, _selectedTarget = _s.selected;
    var _view = _full ? {x: MINIMAP.x, y: MINIMAP.y, scale: MINIMAP.scale,
        left: 6 * _z, right: display_get_gui_width() - 6 * _z, top: 35 * _z, bottom: display_get_gui_height() - 6 * _z}
        : QOL_GPS_MinimapView();
    var _inset = _full ? 0 : 5 * _z, _left = _view.left + _inset, _right = _view.right - _inset;
    var _top = _view.top + _inset, _bottom = _view.bottom - _inset;
    var _mx = _view.x, _my = _view.y, _scale = _view.scale / 16;
    var _targets = _s.targets, _count = array_length(_targets);
    var _selection = is_undefined(_selectedTarget) ? -1 : _selectedTarget.category;
    var _pinSize = (_full ? 12 : 9) * _z;
    var _npcSize = _full ? min(12 * _z, max(4 * _z, _view.scale * 2)) : 5 * _z;
    for (var _i = 0; _i < _count; _i++) {
        var _t = _targets[_i], _category = _t.category;
        if (_category == 4 && _selection != 4) continue;
        var _x = _mx + _t.x * _scale;
        if (_x < _left || _x > _right) continue;
        var _y = _my + _t.y * _scale;
        if (_y < _top || _y > _bottom) continue;
        var _selected = _selection == _category && QOL_GPS_SameTarget(_selectedTarget, _t);
        if (_selected) {
            draw_set_color(c_yellow);
            draw_circle(_x, _y, 8 * _z, true);
        }
        if (_category == 4) continue;
        QOL_GPS_Icon(_s, _t.sprite, _x, _y, _category == 3 ? _pinSize : _npcSize,
            _selected ? c_yellow : (_category == 0 ? c_aqua : c_white));
    }
}

function QOL_GPS_Navigation(_s) {
    var _t = _s.selected, _z = GUI_SCALE;
    if (is_undefined(_t) || _s.full || _s.status != "") return;
    var _gw = display_get_gui_width(), _gh = display_get_gui_height();
    var _x = (_t.x - CAMERA_X) * _z, _y = (_t.y - CAMERA_Y) * _z;
    var _margin = 38 * _z;
    if (_x >= _margin && _x <= _gw - _margin && _y >= _margin && _y <= _gh - _margin) {
        draw_set_color(c_yellow);
        draw_circle(_x, _y, 12 * _z, true);
        return;
    }
    var _px = (MY_PLAYER.x - CAMERA_X) * _z, _py = (MY_PLAYER.y - CAMERA_Y) * _z;
    var _dx = _x - _px, _dy = _y - _py, _ratio = 1;
    if (_dx > 0) _ratio = min(_ratio, (_gw - _margin - _px) / _dx);
    if (_dx < 0) _ratio = min(_ratio, (_margin - _px) / _dx);
    if (_dy > 0) _ratio = min(_ratio, (_gh - _margin - _py) / _dy);
    if (_dy < 0) _ratio = min(_ratio, (_margin - _py) / _dy);
    _x = _px + _dx * _ratio; _y = _py + _dy * _ratio;
    draw_sprite_ext(asset_get_index("sprGUIIngameArrowRight"), 0, _x, _y, _z, _z,
        point_direction(MY_PLAYER.x, MY_PLAYER.y, _t.x, _t.y), c_yellow, 1);
    QOL_GPS_Icon(_s, _t.sprite, _x, _y + 16 * _z, 12 * _z, c_yellow);
}

function QOL_GPS_BossArrow(_c, _z) {
    var _dx = lengthdir_x(_z, _c.angle), _dy = lengthdir_y(_z, _c.angle);
    var _ax = _c.x, _ay = _c.y;
    draw_set_alpha(max(0.9, _c.alpha));
    for (var _layer = 0; _layer < 2; _layer++) {
        var _tip = _layer == 0 ? 7 : 4.5, _wing = _layer == 0 ? 8 : 5;
        var _back = _layer == 0 ? -5 : -2, _notch = _layer == 0 ? -2 : -0.5;
        var _tx = _ax + _dx * _tip, _ty = _ay + _dy * _tip;
        var _bx = _ax + _dx * _back, _by = _ay + _dy * _back;
        var _nx = _ax + _dx * _notch, _ny = _ay + _dy * _notch;
        var _ink = make_color_rgb(36, 19, 30);
        draw_set_color(_layer == 0 ? _ink : make_color_rgb(255, 104, 65));
        draw_triangle(_tx, _ty, _bx + _dy * _wing, _by - _dx * _wing, _nx, _ny, false);
        draw_set_color(_layer == 0 ? _ink : make_color_rgb(214, 32, 33));
        draw_triangle(_tx, _ty, _nx, _ny, _bx - _dy * _wing, _by + _dx * _wing, false);
    }
}

function QOL_GPS_DrawBossCursors(_s) {
    var _cursors = QOL_GPS_BossCursors();
    _s.bossCursors = _cursors;
    for (var _i = 0; _i < array_length(_cursors); _i++) {
        var _c = _cursors[_i], _sprite = _c.sprite, _z = _c.unit;
        var _cx = round(_c.headX), _cy = round(_c.headY), _radius = _c.size / 2 + 4.5 * _z;
        draw_set_alpha(_c.alpha);
        draw_set_color(make_color_rgb(36, 19, 30));
        draw_circle(_cx, _cy, _radius, false);
        draw_set_color(make_color_rgb(168, 39, 46));
        draw_circle(_cx, _cy, _radius - _z, false);
        draw_set_color(make_color_rgb(255, 162, 84));
        draw_circle(_cx, _cy - _z, _radius - 2 * _z, false);
        draw_set_color(make_color_rgb(47, 31, 47));
        draw_circle(_cx, _cy, _radius - 3 * _z, false);
        var _bounds = QOL_GPS_FrameBounds(_sprite, 0);
        var _scale = _c.size / max(sprite_get_width(_sprite), sprite_get_height(_sprite));
        var _hx = _cx + (sprite_get_xoffset(_sprite) - sprite_get_width(_sprite) / 2 - _bounds.dx) * _scale;
        var _hy = _cy + (sprite_get_yoffset(_sprite) - sprite_get_height(_sprite) / 2 - _bounds.dy) * _scale;
        draw_sprite_ext(_sprite, 0, _hx + 1, _hy + 1, _scale, _scale, 0, c_white, _c.alpha);
        QOL_GPS_BossArrow(_c, _z);
    }
}

function QOL_GPS_Draw(_s) {
    var _colour = draw_get_color(), _alpha = draw_get_alpha();
    if (!is_undefined(_s.walk) || _s.walkStatus != "") QOL_GPS_WalkDraw(_s);
    if (array_length(_s.targets)) QOL_GPS_DrawTargets(_s);
    if (_s.walkStatus == "" && !is_undefined(_s.selected)) QOL_GPS_Navigation(_s);
    if (!_s.full) QOL_GPS_DrawBossCursors(_s);
    else QOL_GPS_Panel(_s);
    if (!is_undefined(_s.drag) && _s.drag.moved) QOL_GPS_Icon(_s, _s.selected.sprite, _s.input.x, _s.input.y, 14 * GUI_SCALE, c_yellow);
    draw_set_color(_colour); draw_set_alpha(_alpha);
}

OnModDrawEnd(function() {
    var _s = QOL_GPS_State();
    if (!_s.full || !_s.visible || is_undefined(_s.input) || MINIMAP.teleportMode || instance_exists(asset_get_index("objGUITextInput"))) return;
    var _l = _s.layout;
    if (!is_undefined(_l.popup)) return;
    if (_s.hover >= 0 && _l.controls[_s.hover].kind == "kind") {
        var _label = QOL_GPS_PinName(_l.controls[_s.hover].index);
        _s.setTooltip(_label, _s.input.x, _s.input.y + 12 * _l.z);
        return;
    }
    if (point_in_rectangle(_s.input.x, _s.input.y, _l.x, _l.y, _l.x + _l.w, _l.y + _l.h)) return;
    var _target = QOL_GPS_HitTarget(_s, _s.input.x, _s.input.y);
    if (!is_undefined(_target)) _s.setTooltip(_target.label, _s.input.x, _s.input.y + 12 * _l.z);
});
