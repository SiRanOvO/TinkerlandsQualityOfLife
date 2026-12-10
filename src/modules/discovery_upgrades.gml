// Keep the stock upgrade key separate from item keys and from the player's upgrade flag.
// Source routes: verification/codex-upgrades-1.6.0.md. Display names come from the live game.
function QOL_UpgradeName(_table, _key) {
    var _db = QOL_DiscoveryDB(_table), _tables = global.__QOL_CodexDiscovery.upgradeNames;
    var _index = variable_struct_get(_tables, _table);
    if (is_undefined(_index) || _index.rows != _db.rows) {
        _index = {rows: _db.rows, ids: {}};
        variable_struct_set(_tables, _table, _index);
    }
    // Native string-lookup maps can omit stock keys. Resolve the real row
    // once per table, including names shared by all 15 pirate upgrades.
    var _id = variable_struct_get(_index.ids, _key);
    if (is_undefined(_id)) {
        // NPC 0 is the Guide, not a sentinel.
        _id = QOL_DiscoveryNamedId(_db, _key, 0);
        variable_struct_set(_index.ids, _key, _id);
    }
    var _row = QOL_DiscoveryRow(_db, _id);
    return QOL_DiscoveryField(_db, _row, _table == "QUEST" ? "title" : "name", "");
}

function QOL_UpgradeNpcName(_key) {
    return string_trim(string_replace(QOL_UpgradeName("NPC", _key), "%Name%", ""));
}

function QOL_UpgradeFlowerText(_first, _second, _zh) {
    return _zh ? _first + "、" + _second + "等地可采集，也可从钓鱼宝箱获得。"
        : "Gather in " + _first + ", " + _second + " and elsewhere, or find in fishing chests.";
}

function QOL_UpgradeBossText(_table, _where, _boss, _zh) {
    var _place = QOL_UpgradeName(_table, _where), _mob = QOL_UpgradeName("MOB", _boss);
    return _zh ? _place + "：击败" + _mob + "。" : _place + ": defeat " + _mob + ".";
}

function QOL_UpgradeQuestText(_npc, _quest, _zh) {
    var _who = QOL_UpgradeNpcName(_npc), _title = QOL_UpgradeName("QUEST", _quest);
    return _zh ? _who + "任务「" + _title + "」的奖励。"
        : "Reward from " + _who + "'s quest: " + _title + ".";
}

function QOL_UpgradeChecklistText(_island, _zh) {
    var _name = QOL_UpgradeName("ISLAND", _island);
    return _zh ? "完成" + _name + "的物品收集清单并领取奖励。"
        : "Claim the reward for completing the " + _name + " item checklist.";
}

function QOL_UpgradeDictionaryText(_key, _island, _zh) {
    var _place = QOL_UpgradeName("ISLAND", _island), _mob, _area;
    switch (_key) {
        case "dictionary_00": case "dictionary_02": case "dictionary_10": case "dictionary_12":
            return _zh ? "在" + _place + "地表调查词典底座。"
                : "Interact with a dictionary pedestal on " + _place + "'s surface.";
        case "dictionary_03": case "dictionary_08": case "dictionary_13": case "dictionary_18":
            return _zh ? "打破" + _place + "地表的词典石碑。"
                : "Break a dictionary stone on " + _place + "'s surface.";
        case "dictionary_04": case "dictionary_14":
            return _zh ? "查看" + _place + "村落里的宝箱。" : "Check a chest in the village on " + _place + ".";
        case "dictionary_06": case "dictionary_16":
            return _zh ? "查看" + _place + "地下的宝箱。" : "Check a chest underground on " + _place + ".";
        case "dictionary_09": case "dictionary_19":
            var _librarian = QOL_UpgradeNpcName("librarian");
            return _zh ? "在" + _place + "向" + _librarian + "购买。"
                : "Buy from " + _librarian + " on " + _place + ".";
        case "dictionary_01": case "dictionary_11": case "dictionary_05":
            _mob = QOL_UpgradeName("MOB", _key == "dictionary_01" ? "dandelion"
                : (_key == "dictionary_11" ? "kitsune" : "wild_dryad_01"));
            if (_key == "dictionary_05") _place = QOL_UpgradeName("BIOME", "day_dungeon");
            return _zh ? _place + "：击败" + _mob + "等敌人有机会掉落。"
                : _place + ": can drop from enemies such as " + _mob + ".";
        case "dictionary_07":
            _area = QOL_UpgradeName("BIOME", "day_dungeon_surface");
            return _zh ? "查看" + _area + "的地表宝箱。" : "Check a surface chest in " + _area + ".";
        case "dictionary_15":
            _place = QOL_UpgradeName("BIOME", "night_dungeon");
            _area = QOL_UpgradeName("BIOME", "night_dungeon_library");
            return _zh ? _place + "、" + _area + "的部分敌人会掉落。"
                : "Some enemies in " + _place + " and " + _area + " can drop it.";
        case "dictionary_17":
            _area = QOL_UpgradeName("BIOME", "night_dungeon_library");
            return _zh ? "查看" + _area + "的宝箱。" : "Check a chest in " + _area + ".";
    }
    return "";
}

function QOL_DiscoveryUpgradeText(_key) {
    var _zh = QOL_Language() == 1;
    switch (_key) {
        case "life_flower": case "mana_flower":
            return QOL_UpgradeFlowerText(QOL_UpgradeName("BIOME", "grasslands"), QOL_UpgradeName("BIOME", "desert"), _zh);
        case "defense_flower":
            return QOL_UpgradeFlowerText(QOL_UpgradeName("ISLAND", "T5_day"), QOL_UpgradeName("ISLAND", "T5_night"), _zh);
        case "dash_upgrade_01":
            var _summon = QOL_UpgradeName("ITEM", "slime_king_crown"), _slime = QOL_UpgradeName("MOB", "boss_slimeking");
            return _zh ? "可在主岛用" + _summon + "召唤并击败" + _slime + "。"
                : "On the main island, use the " + _summon + " to summon and defeat " + _slime + ".";
        case "dash_upgrade_02":
            return QOL_UpgradeBossText("ISLAND", "T1_jungle", "boss_quetzalcoatl", _zh);
        case "speed_upgrade_01":
            var _caves = QOL_UpgradeName("BIOME", "caves"), _spider = QOL_UpgradeName("MOB", "mineral_spider");
            return _zh ? "主岛" + _caves + "：击败" + _spider + "。"
                : "Defeat " + _spider + " in the main island caves.";
        case "dictionary_00": case "dictionary_01": case "dictionary_02": case "dictionary_03": case "dictionary_04":
        case "dictionary_05": case "dictionary_06": case "dictionary_07": case "dictionary_08": case "dictionary_09":
            return QOL_UpgradeDictionaryText(_key, "T5_day", _zh);
        case "dictionary_10": case "dictionary_11": case "dictionary_12": case "dictionary_13": case "dictionary_14":
        case "dictionary_15": case "dictionary_16": case "dictionary_17": case "dictionary_18": case "dictionary_19":
            return QOL_UpgradeDictionaryText(_key, "T5_night", _zh);
        case "luck_upgrade_10":
            return QOL_UpgradeBossText("ISLAND", "T3_OPTIONAL_industrial", "boss_metal_spider", _zh);
        case "hearty_grog": case "mystic_wine": case "mana_grub": case "perfume_flask": case "lucky_coin":
        case "kunai_holster": case "lightning_in_a_bottle": case "seer_orb": case "shiny_scale": case "bomb_safety_manual":
        case "essence_melee": case "essence_ranged": case "essence_magic": case "essence_musical": case "rigged_dice":
            var _island = QOL_UpgradeName("ISLAND", "OPTIONAL_pirate");
            var _seller = QOL_UpgradeNpcName("pirate_unique"), _token = QOL_UpgradeName("ITEM", "pirate_unique_token");
            return _zh ? "在" + _island + "找" + _seller + "，用" + _token + "兑换。"
                : "Trade " + _token + " with " + _seller + " at the " + _island + ".";
        case "fisherfish": return QOL_UpgradeQuestText("fisherman", "fishing_fungal", _zh);
        case "speed_upgrade_02": return QOL_UpgradeQuestText("guide", "guide_house", _zh);
        case "oxygened": return QOL_UpgradeBossText("BIOME", "coraline_fields", "boss_deep_sea_king", _zh);
        case "day_scroll": return QOL_UpgradeChecklistText("T5_day", _zh);
        case "night_scroll": return QOL_UpgradeChecklistText("T5_night", _zh);
    }
    return "";
}
