// Target Reforge -- Tinkerlands' official GML mod runtime.
// Database fields and native UI checked against Steam playtest build 26623239.

function QOL_AR_Locale() {
    if (!variable_global_exists("__LANG_ENUM") || !variable_global_exists("__ALL_LANGS__")) return 0;
    var _index = variable_global_get("__LANG_ENUM");
    var _languages = variable_global_get("__ALL_LANGS__");
    if (!is_array(_languages) || !is_real(_index) || _index < 0 || _index >= array_length(_languages)) return 0;
    var _language = _languages[_index];
    if (_language == "chinese_simplified") return 1;
    if (_language == "chinese_traditional") return 2;
    return 0;
}

function QOL_AR_Strings(_locale) {
    var _cn = _locale != 0;
    var _tw = _locale == 2;
    return {
        title: _cn ? (_tw ? "更好的重鑄" : "更好的重铸") : "Target Reforge",
        current: _cn ? (_tw ? "目前詞綴：" : "当前词条：") : "Current: ",
        normal: _cn ? "普通" : "Normal",
        slot: _cn ? (_tw ? "請把裝備放入重鑄槽" : "请把装备放入重铸槽") : "Place equipment in the reforge slot",
        coins: _cn ? (_tw ? "使用金幣" : "使用金币") : "Use coins",
        tokens: _cn ? (_tw ? "使用重鑄代幣" : "使用重铸代币") : "Use reforge tokens",
        start: _cn ? (_tw ? "開始自動重鑄" : "开始自动重铸") : "Start reforging",
        stop: _cn ? (_tw ? "停止重鑄" : "停止重铸") : "Stop reforging",
        attempts: _cn ? (_tw ? "次數：" : "次数：") : "Attempts: ",
        spent: _cn ? "消耗：" : "Spent: ",
        tokenUnit: _cn ? (_tw ? " 代幣" : " 代币") : " tokens",
        footer: _cn ? (_tw ? "拖曳標題列移動 · Esc / F6 停止" : "拖动标题栏移动 · Esc / F6 停止") : "Drag title to move · Esc / F6 to stop",
        idle: _cn ? (_tw ? "放入裝備，選擇目標後開始" : "放入装备，选择目标后开始") : "Choose a target, then press Start",
        invalid: _cn ? (_tw ? "請先放入可重鑄的裝備" : "请先放入可重铸的装备") : "Place reforgeable equipment in the slot",
        invalid_target: _cn ? (_tw ? "請選擇適用於此裝備的目標" : "请选择适用于此装备的目标") : "Choose a target available for this item",
        already: _cn ? (_tw ? "已達到目標，未消耗資源" : "已达到目标，未消耗资源") : "Already at target; nothing spent",
        running: _cn ? (_tw ? "正在自動重鑄…" : "正在自动重铸…") : "Reforging...",
        success: _cn ? (_tw ? "已達到目標詞綴！" : "已达到目标词条！") : "Target reached!",
        closed: _cn ? (_tw ? "重鑄視窗已關閉，已停止" : "重铸窗口已关闭，已停止") : "Reforge window closed; stopped",
        changed: _cn ? (_tw ? "裝備已更換，已停止" : "装备已更换，已停止") : "Equipment changed; stopped",
        invalid_cost: _cn ? (_tw ? "讀取費用失敗，已停止" : "读取费用失败，已停止") : "Could not read price; stopped",
        no_coins: _cn ? (_tw ? "金幣不足，已停止" : "金币不足，已停止") : "Not enough coins; stopped",
        no_tokens: _cn ? (_tw ? "重鑄代幣不足，已停止" : "重铸代币不足，已停止") : "Not enough reforge tokens; stopped",
        cancelled: _cn ? "已停止" : "Stopped",
        dragging: _cn ? (_tw ? "移動面板，已停止重鑄" : "移动面板，已停止重铸") : "Moving panel; reforging stopped",
        manual: _cn ? (_tw ? "已手動停止" : "已手动停止") : "Stopped manually",
        unfocused: _cn ? (_tw ? "遊戲失去焦點，已停止" : "游戏失去焦点，已停止") : "Game lost focus; stopped",
        error: _cn ? (_tw ? "重鑄執行失敗，已停止" : "重铸执行失败，已停止") : "Reforge failed; stopped",
        stats: _cn ? (_tw ? ["傷害","擊退","暴擊率","耗魔","速度","生命","魔力","防禦"] : ["伤害","击退","暴击率","耗蓝","速度","生命","法力","防御"]) : ["Damage","Knockback","Crit","Mana use","Speed","HP","MP","Defense"],
        coinUnits: _cn ? (_tw ? ["鉑幣","金幣","銀幣","銅幣"] : ["铂金币","金币","银币","铜币"]) : ["p","g","s","c"]
    };
}

function QOL_AR_EnglishAffix(_id) {
    var _names = ["Normal", "Useless", "Deteriorated", "Old", "Slow", "Fast", "Powerful", "Overpowered", "Legendary", "Lucky", "Critical", "Beast", "Compressed", "Brutal", "Bloody", "Deadly", "Swift", "Rapid", "Hurricane", "Smart", "Blessed", "Spiritual", "Mystic", "Arcane", "Ethereal", "Enlightened", "Mystical", "Enduring", "Energetic", "Vigorous", "Vital", "Fierce", "Destructive", "Savage", "Merciless", "Sturdy", "Guarded", "Unbreakable", "Fortified", "Lightning", "Frenzied", "Turbo", "Blazing"];
    if (_id >= 0 && _id < array_length(_names)) return _names[_id];
    return "Normal";
}

function QOL_AR_AffixName(_id, _locale) {
    if (_locale == 0) return QOL_AR_EnglishAffix(_id);
    if (_id == E_ITEM_AFFIX.normal) return "普通";
    // Resolve at draw time so a language change also updates the displayed affix.
    var _name = db_affix(_id, E_ITEM_AFFIX_DATA.name);
    if (is_string(_name) && _name != "") return _name;
    return QOL_AR_EnglishAffix(_id);
}

function QOL_AR_Money(_value, _locale) {
    var _ui = QOL_AR_Strings(_locale);
    var _units = [1000000, 10000, 100, 1];
    var _left = max(0, floor(_value));
    var _out = "";
    for (var _i = 0; _i < 4; _i++) {
        var _amount = floor(_left / _units[_i]);
        _left -= _amount * _units[_i];
        if (_amount > 0 || (_i == 3 && _out == "")) {
            if (_out != "") _out += "  ";
            _out += string(_amount) + (_locale == 0 ? "" : " ") + _ui.coinUnits[_i];
        }
    }
    return _out;
}

function QOL_AR_ReadAffix(_id) {
    return {
        id: _id,
        name: db_affix(_id, E_ITEM_AFFIX_DATA.name),
        kind: db_affix(_id, E_ITEM_AFFIX_DATA.type),
        weight: db_affix(_id, E_ITEM_AFFIX_DATA.weight),
        stats: [
            db_affix(_id, E_ITEM_AFFIX_DATA.damage) - 1,
            db_affix(_id, E_ITEM_AFFIX_DATA.knockback) - 1,
            db_affix(_id, E_ITEM_AFFIX_DATA.crit_chance) - 1,
            1 - db_affix(_id, E_ITEM_AFFIX_DATA.mp_consumption),
            db_affix(_id, E_ITEM_AFFIX_DATA.speed) - 1,
            db_affix(_id, E_ITEM_AFFIX_DATA.hp_increase),
            db_affix(_id, E_ITEM_AFFIX_DATA.mp_increase),
            db_affix(_id, E_ITEM_AFFIX_DATA.defense_increase)
        ]
    };
}

function QOL_AR_Dominates(_a, _b) {
    var _better = false;
    for (var _i = 0; _i < array_length(_a); _i++) {
        if (_a[_i] < _b[_i]) return false;
        if (_a[_i] > _b[_i]) _better = true;
    }
    return _better;
}

function QOL_AR_Catalog() {
    // Group by the benefit being pursued; preserve each group's strongest tier.
    var _groups = [
        {ids: [E_ITEM_AFFIX.powerful, E_ITEM_AFFIX.overpower, E_ITEM_AFFIX.legendary]},
        {ids: [E_ITEM_AFFIX.lucky, E_ITEM_AFFIX.critical]},
        {ids: [E_ITEM_AFFIX.beast, E_ITEM_AFFIX.pressure]},
        {ids: [E_ITEM_AFFIX.brutal, E_ITEM_AFFIX.bloody, E_ITEM_AFFIX.deadly]},
        {ids: [E_ITEM_AFFIX.fastt, E_ITEM_AFFIX.swift, E_ITEM_AFFIX.rapid, E_ITEM_AFFIX.hurricane]},
        {ids: [E_ITEM_AFFIX.smart, E_ITEM_AFFIX.blessed, E_ITEM_AFFIX.spiritual, E_ITEM_AFFIX.mystic]},
        {ids: [E_ITEM_AFFIX.arcane, E_ITEM_AFFIX.ethereal, E_ITEM_AFFIX.enlightened, E_ITEM_AFFIX.mystical]},
        {ids: [E_ITEM_AFFIX.enduring, E_ITEM_AFFIX.energetic, E_ITEM_AFFIX.vigorous, E_ITEM_AFFIX.vital]},
        {ids: [E_ITEM_AFFIX.fierce, E_ITEM_AFFIX.destructive, E_ITEM_AFFIX.savage, E_ITEM_AFFIX.merciless]},
        {ids: [E_ITEM_AFFIX.sturdy, E_ITEM_AFFIX.guarded, E_ITEM_AFFIX.unbreakable, E_ITEM_AFFIX.fortified]},
        {ids: [E_ITEM_AFFIX.lightning, E_ITEM_AFFIX.frenzied, E_ITEM_AFFIX.turbo, E_ITEM_AFFIX.blazing]}
    ];
    var _out = [];
    for (var _g = 0; _g < array_length(_groups); _g++) {
        var _group = _groups[_g];
        var _candidates = [];
        for (var _i = 0; _i < array_length(_group.ids); _i++) {
            var _row = QOL_AR_ReadAffix(_group.ids[_i]);
            var _positive = false;
            var _negative = false;
            for (var _k = 0; _k < array_length(_row.stats); _k++) {
                if (_row.stats[_k] < 0) _negative = true;
                if (_row.stats[_k] > 0) _positive = true;
            }
            if (!_negative && _positive && _row.weight > 0) {
                _row.english = QOL_AR_EnglishAffix(_row.id);
                _row.manaOnly = (_g == 5);
                array_push(_candidates, _row);
            }
        }
        for (var _i = 0; _i < array_length(_candidates); _i++) {
            var _dominated = false;
            for (var _j = 0; _j < array_length(_candidates); _j++) {
                if (QOL_AR_Dominates(_candidates[_j].stats, _candidates[_i].stats)) _dominated = true;
            }
            if (!_dominated) array_push(_out, _candidates[_i]);
        }
    }
    return _out;
}

function QOL_AR_Options(_catalog, _kind, _mana) {
    var _out = [];
    for (var _i = 0; _i < array_length(_catalog); _i++) {
        var _row = _catalog[_i];
        if (_row.kind == _kind && (!_row.manaOnly || _mana > 0)) array_push(_out, _row);
    }
    return _out;
}

function QOL_AR_HasTarget(_options, _target) {
    for (var _i = 0; _i < array_length(_options); _i++) {
        if (_options[_i].id == _target) return true;
    }
    return false;
}

function QOL_AR_DefaultOps() {
    return {
        cost: function(_ctx) {
            var _native = method(undefined, asset_get_index("calculate_reforge_cost"));
            return _native(_ctx.itemID, _ctx.affix);
        },
        money: function(_ctx) { return get_coin_player_money(); },
        tokens: function(_ctx) {
            var _native = method(undefined, asset_get_index("container_count_item"));
            return _native(_ctx.inventory, _ctx.token);
        },
        roll: function(_ctx) { Item.Reforge(_ctx.item); },
        affix: function(_ctx) { return Item.GetProperty(_ctx.item, E_ITEM_DATA.affix); },
        payCoins: function(_ctx, _cost) { player_coin_remove_from_value(_cost); },
        payToken: function(_ctx) { Container.DeleteItem(_ctx.inventory, _ctx.token, 1); }
    };
}

function QOL_AR_Init(_s) {
    _s.catalog = QOL_AR_Catalog();
    _s.ops = QOL_AR_DefaultOps();
    _s.running = false;
    _s.target = E_ITEM_AFFIX.legendary;
    _s.payment = 0;
    _s.owner = noone;
    _s.item = undefined;
    _s.itemID = undefined;
    _s.attempts = 0;
    _s.spent = 0;
    _s.spentPayment = 0;
    _s.nextAt = 0;
    _s.interval = 120;
    _s.message = "idle";
    _s.status = "idle";
    _s.panel = [0, 0, 0, 0];
    _s.collapsed = false;
    _s.positioned = false;
    _s.panelX = 0;
    _s.panelY = 0;
    _s.dragging = false;
    _s.dragOffsetX = 0;
    _s.dragOffsetY = 0;
    _s.pointerX = -1;
    _s.pointerY = -1;
    _s.shielded = false;
    _s.savedInput = [];
    _s.skin = {panel: asset_get_index("sprGUI9SliceShop"), row: asset_get_index("sprGUI9SliceSmallWood"),
        selected: asset_get_index("sprGUI9SliceWood01"), hover: asset_get_index("sprGUI9SliceButton02")};
    _s.ready = true;
}

function QOL_AR_Stop(_s, _status, _message) {
    _s.running = false;
    _s.status = _status;
    _s.message = _message;
}

function QOL_AR_State() {
    var _s = ModInstance.Find("SiRansQoL.TargetReforge");
    if (!ModInstance.Exists(_s)) _s = ModInstance.Create("SiRansQoL.TargetReforge", undefined, undefined, undefined, undefined, "");
    if (!variable_instance_exists(_s, "ready")) QOL_AR_Init(_s);
    return _s;
}

function QOL_AR_Start(_s, _ctx, _now) {
    if (is_undefined(_ctx) || !_ctx.valid) {
        QOL_AR_Stop(_s, "invalid", "invalid");
        return;
    }
    var _options = QOL_AR_Options(_s.catalog, _ctx.kind, _ctx.mana);
    if (!QOL_AR_HasTarget(_options, _s.target)) {
        QOL_AR_Stop(_s, "invalid_target", "invalid_target");
        return;
    }
    _s.owner = _ctx.owner;
    _s.item = _ctx.item;
    _s.itemID = _ctx.itemID;
    _s.attempts = 0;
    _s.spent = 0;
    _s.spentPayment = _s.payment;
    _s.nextAt = _now;
    if (_ctx.affix == _s.target) {
        QOL_AR_Stop(_s, "success", "already");
        return;
    }
    _s.running = true;
    _s.status = "running";
    _s.message = "running";
}

function QOL_AR_Tick(_s, _ctx, _now) {
    if (!_s.running) return;
    if (is_undefined(_ctx) || !_ctx.valid || _ctx.owner != _s.owner) {
        QOL_AR_Stop(_s, "closed", "closed");
        return;
    }
    if (_ctx.item != _s.item || _ctx.itemID != _s.itemID) {
        QOL_AR_Stop(_s, "changed", "changed");
        return;
    }
    if (_ctx.affix == _s.target) {
        QOL_AR_Stop(_s, "success", "success");
        return;
    }
    if (!QOL_AR_HasTarget(QOL_AR_Options(_s.catalog, _ctx.kind, _ctx.mana), _s.target)) {
        QOL_AR_Stop(_s, "invalid_target", "invalid_target");
        return;
    }
    if (_now < _s.nextAt) return;
    var _cost = 1;
    if (_s.payment == 0) {
        _cost = _s.ops.cost(_ctx);
        if (!is_real(_cost) || is_nan(_cost) || is_infinity(_cost) || _cost < 0) {
            QOL_AR_Stop(_s, "invalid_cost", "invalid_cost");
            return;
        }
        if (_s.ops.money(_ctx) < _cost) {
            QOL_AR_Stop(_s, "funds", "no_coins");
            return;
        }
    } else if (_s.ops.tokens(_ctx) < 1) {
        QOL_AR_Stop(_s, "funds", "no_tokens");
        return;
    }
    // Same order as objGUIReforgeController: native random reforge, then payment.
    _s.ops.roll(_ctx);
    if (_s.payment == 0) _s.ops.payCoins(_ctx, _cost);
    else _s.ops.payToken(_ctx);
    _s.attempts += 1;
    _s.spent += _cost;
    _s.nextAt = _now + _s.interval;
    // Check immediately after every single attempt; never batch past a match.
    if (_s.ops.affix(_ctx) == _s.target) QOL_AR_Stop(_s, "success", "success");
}

function QOL_AR_Context() {
    var _object = asset_get_index("objGUIReforgeController");
    if (_object == -1 || !instance_exists(_object)) return undefined;
    var _gui = instance_find(_object, 0);
    if (!variable_instance_exists(_gui, "container")) return undefined;
    var _ctx = {owner: _gui, valid: false, item: undefined, itemID: -1, kind: 0, mana: 0, affix: 0,
        inventory: undefined, token: undefined};
    if (!Container.Exists(_gui.container)) return _ctx;
    var _item = Container.GetItem(_gui.container, 0, 0);
    if (is_undefined(_item) || !ds_exists(_item, ds_type_map)) return _ctx;
    var _id = Item.GetProperty(_item, E_ITEM_DATA.id);
    if (!item_is_reforgeable(_id)) return _ctx;
    _ctx.item = _item;
    _ctx.itemID = _id;
    _ctx.kind = (Item.GetProperty(_item, E_ITEM_DATA.type) == "Accesory") ? 1 : 0;
    _ctx.mana = Item.GetProperty(_item, E_ITEM_DATA.mana_consumption);
    _ctx.affix = Item.GetProperty(_item, E_ITEM_DATA.affix);
    _ctx.inventory = variable_global_get("__INVENTORY");
    _ctx.token = _gui.tokenItem;
    _ctx.valid = true;
    return _ctx;
}

function QOL_AR_Number(_value) {
    var _rounded = round(_value);
    if (_value == _rounded) return string(_rounded);
    return string_format(_value, 0, 2);
}

function QOL_AR_Details(_row, _locale = undefined) {
    if (is_undefined(_locale)) _locale = QOL_AR_Locale();
    var _ui = QOL_AR_Strings(_locale);
    var _labels = _ui.stats;
    var _text = "";
    var _count = 0;
    for (var _i = 0; _i < 8; _i++) {
        var _v = _row.stats[_i];
        if (_v != 0) {
            if (_count == 3) _text += "\n";
            else if (_count > 0) _text += "  ";
            _text += _labels[_i];
            if (_i < 5) _text += " x" + QOL_AR_Number((_i == 3) ? 1 - _v : 1 + _v);
            else _text += " +" + QOL_AR_Number(_v);
            _count += 1;
        }
    }
    return _text;
}

function QOL_AR_Hit(_rect, _mx, _my) {
    return _mx >= _rect[0] && _mx <= _rect[2] && _my >= _rect[1] && _my <= _rect[3];
}

// Layout is shared by hit testing and drawing, including after dragging/resizing.
function QOL_AR_Layout(_s, _ctx, _gw, _gh) {
    var _scale = clamp(_gh / 900, 0.8, 2.4);
    var _w = min(362 * _scale, _gw - 20);
    var _options = [];
    if (_ctx.valid) _options = QOL_AR_Options(_s.catalog, _ctx.kind, _ctx.mana);
    if (array_length(_options) > 0 && !QOL_AR_HasTarget(_options, _s.target) && !_s.running) _s.target = _options[0].id;
    var _h = (_s.collapsed ? 40 : 248 + 58 * max(1, array_length(_options))) * _scale;
    if (!_s.positioned) {
        _s.panelX = _gw - _w - 16 * _scale;
        _s.panelY = (_gh - _h) / 2;
        _s.positioned = true;
    }
    _s.panelX = clamp(_s.panelX, 8, max(8, _gw - _w - 8));
    _s.panelY = clamp(_s.panelY, 8, max(8, _gh - _h - 8));
    var _x = _s.panelX;
    var _y = _s.panelY;
    _s.panel = [_x, _y, _x + _w, _y + _h];
    var _rows = [];
    var _top = _y + 74 * _scale;
    for (var _i = 0; _i < array_length(_options); _i++) {
        array_push(_rows, [_x + 11 * _scale, _top, _x + _w - 11 * _scale, _top + 53 * _scale]);
        _top += 58 * _scale;
    }
    if (array_length(_options) == 0) _top += 58 * _scale;
    var _half = (_w - 29 * _scale) / 2;
    return {x: _x, y: _y, w: _w, h: _h, scale: _scale, options: _options, rows: _rows,
        header: [_x, _y, _x + _w - 43 * _scale, _y + 40 * _scale],
        collapse: [_x + _w - 35 * _scale, _y + 7 * _scale, _x + _w - 9 * _scale, _y + 32 * _scale],
        coins: [_x + 11 * _scale, _top, _x + 11 * _scale + _half, _top + 29 * _scale],
        tokens: [_x + 18 * _scale + _half, _top, _x + _w - 11 * _scale, _top + 29 * _scale],
        start: [_x + 11 * _scale, _top + 38 * _scale, _x + _w - 11 * _scale, _top + 73 * _scale],
        statusY: _top + 81 * _scale};
}

function QOL_AR_CachedInput(_key) {
    if (!variable_global_exists(_key)) return false;
    return variable_global_get(_key) == true;
}

function QOL_AR_ReadInput() {
    // Evaluate native calls separately: the mod VM miscompiles nested call arguments.
    var _mx = device_mouse_x_to_gui(0);
    var _my = device_mouse_y_to_gui(0);
    var _lp = mouse_check_button_pressed(mb_left);
    var _ld = mouse_check_button(mb_left);
    var _rp = mouse_check_button_pressed(mb_right);
    var _cachedLP = QOL_AR_CachedInput("__K_MENU_LEFT_CLICK_PRESSED");
    var _cachedLD = QOL_AR_CachedInput("__K_MENU_LEFT_CLICK");
    var _cachedRP = QOL_AR_CachedInput("__K_MENU_RIGHT_CLICK_PRESSED");
    var _escape = keyboard_check_pressed(vk_escape);
    var _f6 = keyboard_check_pressed(vk_f6);
    var _focus = window_has_focus();
    return {x: _mx, y: _my, leftPressed: _lp || _cachedLP, leftDown: _ld || _cachedLD,
        rightPressed: _rp || _cachedRP, cancel: _escape || _f6, focused: _focus};
}

function QOL_AR_InputKeys() {
    return ["__MOUSE_WINDOW_X__", "__MOUSE_WINDOW_Y__", "__K_MENU_LEFT_CLICK",
        "__K_MENU_LEFT_CLICK_PRESSED", "__K_MENU_LEFT_CLICK_RELEASED",
        "__K_MENU_RIGHT_CLICK", "__K_MENU_RIGHT_CLICK_PRESSED", "__K_MENU_RIGHT_CLICK_RELEASED"];
}

function QOL_AR_BlockNativeUI(_s) {
    if (_s.shielded) return;
    var _keys = QOL_AR_InputKeys();
    _s.savedInput = [];
    for (var _i = 0; _i < array_length(_keys); _i++) {
        var _key = _keys[_i];
        var _exists = variable_global_exists(_key);
        var _value = undefined;
        if (_exists) _value = variable_global_get(_key);
        array_push(_s.savedInput, {exists: _exists, value: _value});
        if (_exists) variable_global_set(_key, _i < 2 ? -100000 : false);
    }
    _s.shielded = true;
}

function QOL_AR_RestoreNativeUI(_s) {
    if (!_s.shielded) return;
    var _keys = QOL_AR_InputKeys();
    for (var _i = 0; _i < array_length(_keys); _i++) {
        var _saved = _s.savedInput[_i];
        if (_saved.exists) variable_global_set(_keys[_i], _saved.value);
    }
    _s.shielded = false;
}

// Run once before native Draw GUI events. Drawing itself never changes state.
function QOL_AR_Frame(_s, _ctx, _input, _now, _gw, _gh) {
    _s.pointerX = _input.x;
    _s.pointerY = _input.y;
    if (is_undefined(_ctx)) {
        _s.dragging = false;
        if (_s.running) QOL_AR_Stop(_s, "closed", "closed");
        return false;
    }
    var _layout = QOL_AR_Layout(_s, _ctx, _gw, _gh);
    var _inside = QOL_AR_Hit(_s.panel, _input.x, _input.y);
    if (!_input.focused || _input.cancel) {
        _s.dragging = false;
        if (_s.running) QOL_AR_Stop(_s, "cancelled", "cancelled");
        return _inside;
    }
    if (_s.dragging) {
        if (_input.leftDown) {
            _s.panelX = _input.x - _s.dragOffsetX;
            _s.panelY = _input.y - _s.dragOffsetY;
            QOL_AR_Layout(_s, _ctx, _gw, _gh);
        } else _s.dragging = false;
        return true;
    }
    if (_input.leftPressed) {
        if (QOL_AR_Hit(_layout.header, _input.x, _input.y)) {
            _s.dragging = true;
            _s.dragOffsetX = _input.x - _layout.x;
            _s.dragOffsetY = _input.y - _layout.y;
            if (_s.running) QOL_AR_Stop(_s, "cancelled", "dragging");
            return true;
        }
        if (_inside) {
            if (QOL_AR_Hit(_layout.collapse, _input.x, _input.y) && !_s.running) {
                _s.collapsed = !_s.collapsed;
            } else if (!_s.collapsed) {
                if (QOL_AR_Hit(_layout.start, _input.x, _input.y)) {
                    if (_s.running) QOL_AR_Stop(_s, "cancelled", "manual");
                    else QOL_AR_Start(_s, _ctx, _now);
                } else if (!_s.running) {
                    for (var _i = 0; _i < array_length(_layout.rows); _i++) {
                        if (QOL_AR_Hit(_layout.rows[_i], _input.x, _input.y)) _s.target = _layout.options[_i].id;
                    }
                    if (QOL_AR_Hit(_layout.coins, _input.x, _input.y)) _s.payment = 0;
                    if (QOL_AR_Hit(_layout.tokens, _input.x, _input.y)) _s.payment = 1;
                }
            }
        } else if (_s.running) QOL_AR_Stop(_s, "cancelled", "manual");
    }
    if (_input.rightPressed && _s.running) QOL_AR_Stop(_s, "cancelled", "manual");
    // Start executes its first attempt on the same click, then keeps the normal cadence.
    try {
        QOL_AR_Tick(_s, _ctx, _now);
    } catch (_error) {
        QOL_AR_Stop(_s, "error", "error");
        show_debug_message("TargetReforge: error " + string(_error));
    }
    return _inside;
}

function QOL_AR_Button(_s, _rect, _selected, _enabled, _scale) {
    var _hover = QOL_AR_Hit(_rect, _s.pointerX, _s.pointerY);
    draw_set_alpha(1);
    draw_set_color(c_white);
    var _sprite = _selected ? _s.skin.selected : (_hover && _enabled ? _s.skin.hover : _s.skin.row);
    var _w = _rect[2] - _rect[0];
    var _h = _rect[3] - _rect[1];
    GUI.DrawContainer(_rect[0], _rect[1], _w, _h, _sprite, _scale, false);
}

function QOL_AR_Draw(_s, _ctx) {
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    var _layout = QOL_AR_Layout(_s, _ctx, _gw, _gh);
    var _scale = _layout.scale;
    var _textScale = _scale * 1.4;
    var _w = _layout.w;
    var _rowH = 58 * _scale;
    var _options = _layout.options;
    var _h = _layout.h;
    var _x = _layout.x;
    var _y = _layout.y;
    var _oldColor = draw_get_color();
    var _oldAlpha = draw_get_alpha();
    var _locale = QOL_AR_Locale();
    var _ui = QOL_AR_Strings(_locale);
    var _cream = make_color_rgb(255, 235, 202);
    var _muted = make_color_rgb(215, 182, 155);
    var _gold = make_color_rgb(255, 217, 128);
    var _green = make_color_rgb(162, 220, 145);
    _s.panel = [_x, _y, _x + _w, _y + _h];
    draw_set_alpha(1);
    draw_set_color(c_white);
    GUI.DrawContainer(_x, _y, _w, _h, _s.skin.panel, _scale * 1.5, false);
    GUI.DrawText(_x + 16 * _scale, _y + 22 * _scale, _ui.title, 4, _cream, 1, _textScale);
    QOL_AR_Button(_s, _layout.collapse, false, !_s.running, _scale);
    GUI.DrawText(_x + _w - 22 * _scale, _y + 19.5 * _scale, _s.collapsed ? "+" : "-", 5, _cream, 1, _scale);
    if (!_s.collapsed) {
        var _top = _y + 47 * _scale;
        var _current = _ui.slot;
        if (_ctx.valid) {
            var _name = QOL_AR_AffixName(_ctx.affix, _locale);
            _current = _ui.current + _name;
        }
        GUI.DrawText(_x + 16 * _scale, _top, _current, 7, _cream, 1, _textScale * 0.9);
        _top += 27 * _scale;
        for (var _i = 0; _i < array_length(_options); _i++) {
            var _row = _options[_i];
            var _selected = _row.id == _s.target;
            QOL_AR_Button(_s, _layout.rows[_i], _selected, !_s.running, _scale);
            var _affixName = QOL_AR_AffixName(_row.id, _locale);
            var _title = (_selected ? "> " : "  ") + _affixName;
            var _titleColor = _selected ? _gold : _cream;
            GUI.DrawText(_x + 20 * _scale, _top + 7 * _scale, _title, 7, _titleColor, 1, _textScale);
            var _details = QOL_AR_Details(_row, _locale);
            GUI.DrawText(_x + 20 * _scale, _top + 27 * _scale, _details, 7, _muted, 1, _scale * 1.05);
            _top += _rowH;
        }
        if (array_length(_options) == 0) _top += _rowH;
        var _half = (_w - 29 * _scale) / 2;
        QOL_AR_Button(_s, _layout.coins, _s.payment == 0, !_s.running, _scale);
        QOL_AR_Button(_s, _layout.tokens, _s.payment == 1, !_s.running, _scale);
        GUI.DrawText(_x + 11 * _scale + _half / 2, _top + 14.5 * _scale, _ui.coins, 5, _cream, 1, _textScale);
        GUI.DrawText(_x + 18 * _scale + _half * 1.5, _top + 14.5 * _scale, _ui.tokens, 5, _cream, 1, _textScale);
        _top += 38 * _scale;
        QOL_AR_Button(_s, _layout.start, _s.running, _ctx.valid || _s.running, _scale);
        var _action = _s.running ? _ui.stop : _ui.start;
        GUI.DrawText(_x + _w / 2, _top + 17.5 * _scale, _action, 5, _cream, 1, _textScale);
        _top += 43 * _scale;
        var _statusColor = _s.status == "success" ? _green : _cream;
        var _message = _ui.idle;
        if (variable_struct_exists(_ui, _s.message)) _message = variable_struct_get(_ui, _s.message);
        GUI.DrawText(_x + 16 * _scale, _top, _message, 7, _statusColor, 1, _textScale * 0.82);
        _top += 24 * _scale;
        var _countText = _ui.attempts + string(_s.attempts);
        GUI.DrawText(_x + 16 * _scale, _top, _countText, 7, _muted, 1, _textScale * 0.85);
        _top += 21 * _scale;
        var _amount = _s.spentPayment == 0 ? QOL_AR_Money(_s.spent, _locale) : QOL_AR_Number(_s.spent) + _ui.tokenUnit;
        var _spentText = _ui.spent + _amount;
        GUI.DrawText(_x + 16 * _scale, _top, _spentText, 7, _muted, 1, _textScale * 0.85);
        _top += 22 * _scale;
        GUI.DrawText(_x + 16 * _scale, _top, _ui.footer, 7, _muted, 1, _textScale * 0.85);
    }
    draw_set_color(_oldColor);
    draw_set_alpha(_oldAlpha);
}

OnModLoad(function() {
    if (!QOL_Enabled("target_reforge")) return;
    var _s = QOL_AR_State();
    show_debug_message("TargetReforge: loaded " + string(array_length(_s.catalog)) + " highest-tier targets.");
});

OnModUpdate(function() {
    if (!QOL_Enabled("target_reforge")) return;
    var _s = QOL_AR_State();
    QOL_AR_RestoreNativeUI(_s);
    if (!_s.running) return;
    if (keyboard_check_pressed(vk_escape) || keyboard_check_pressed(vk_f6)) {
        QOL_AR_Stop(_s, "cancelled", "manual");
        return;
    }
    if (!window_has_focus()) {
        QOL_AR_Stop(_s, "unfocused", "unfocused");
        return;
    }
    var _ctx = QOL_AR_Context();
    if (is_undefined(_ctx)) QOL_AR_Stop(_s, "closed", "closed");
});

OnModDrawEnd(function() {
    if (!QOL_Enabled("target_reforge")) return;
    var _s = QOL_AR_State();
    QOL_AR_RestoreNativeUI(_s);
    var _ctx = QOL_AR_Context();
    var _input = QOL_AR_ReadInput();
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    // current_time is not exposed by this game's mod interpreter.
    var _now = get_timer() / 1000;
    var _capture = QOL_AR_Frame(_s, _ctx, _input, _now, _gw, _gh);
    if (_capture) QOL_AR_BlockNativeUI(_s);
});

OnModDrawGUIEnd(function() {
    if (!QOL_Enabled("target_reforge")) return;
    var _s = QOL_AR_State();
    QOL_AR_RestoreNativeUI(_s);
    var _ctx = QOL_AR_Context();
    if (!is_undefined(_ctx)) QOL_AR_Draw(_s, _ctx);
});
