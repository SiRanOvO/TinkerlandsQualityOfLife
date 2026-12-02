// Target Reforge -- Tinkerlands' official GML mod runtime.
// Database fields and native UI checked against Steam playtest build 26623239.

function QOL_AR_Strings(_locale) {
    var _cn = _locale != 0;
    return {
        title: _cn ? "更好的重铸" : "Target Reforge",
        current: _cn ? "当前词条：" : "Current: ",
        normal: _cn ? "普通" : "Normal",
        slot: _cn ? "请把装备放入重铸槽" : "Place equipment in the reforge slot",
        coins: _cn ? "使用金币" : "Use coins",
        tokens: _cn ? "使用重铸代币" : "Use reforge tokens",
        start: _cn ? "开始自动重铸" : "Start reforging",
        stop: _cn ? "停止重铸" : "Stop reforging",
        attempts: _cn ? "次数：" : "Attempts: ",
        spent: _cn ? "消耗：" : "Spent: ",
        tokenUnit: _cn ? " 代币" : " tokens",
        footer: _cn ? "拖动标题栏移动 · Esc / F6 停止" : "Drag title to move · Esc / F6 to stop",
        idle: _cn ? "放入装备，选择目标后开始" : "Choose a target, then press Start",
        invalid: _cn ? "请先放入可重铸的装备" : "Place reforgeable equipment in the slot",
        invalid_target: _cn ? "请选择适用于此装备的目标" : "Choose a target available for this item",
        already: _cn ? "已达到目标，未消耗资源" : "Already at target; nothing spent",
        running: _cn ? "正在自动重铸…" : "Reforging...",
        success: _cn ? "已达到目标词条！" : "Target reached!",
        closed: _cn ? "重铸窗口已关闭，已停止" : "Reforge window closed; stopped",
        changed: _cn ? "装备已更换，已停止" : "Equipment changed; stopped",
        invalid_cost: _cn ? "读取费用失败，已停止" : "Could not read price; stopped",
        no_coins: _cn ? "金币不足，已停止" : "Not enough coins; stopped",
        no_tokens: _cn ? "重铸代币不足，已停止" : "Not enough reforge tokens; stopped",
        cancelled: _cn ? "已停止" : "Stopped",
        dragging: _cn ? "移动面板，已停止重铸" : "Moving panel; reforging stopped",
        manual: _cn ? "已手动停止" : "Stopped manually",
        unfocused: _cn ? "游戏失去焦点，已停止" : "Game lost focus; stopped",
        error: _cn ? "重铸执行失败，已停止" : "Reforge failed; stopped",
        stats: _cn ? ["伤害","击退","暴击率","耗蓝","速度","生命","法力","防御"] : ["Damage","Knockback","Crit","Mana use","Speed","HP","MP","Defense"],
        coinUnits: _cn ? ["铂金币","金币","银币","铜币"] : ["p","g","s","c"]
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
