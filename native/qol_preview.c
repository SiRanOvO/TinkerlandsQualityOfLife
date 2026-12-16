#include "qol_game_calls.h"
#include "qol_yyc.h"

enum { sprite_ext = 0x09d8f400, call_builtin = 0x09d3f5b0 };
enum { mask_string = 0x09532d70, assign_value = 0x00299780, npc_is_unlocked = 0x08d4fbf0 };

typedef void (*SpriteExt)(void *, int, float, float, float, float, float, float, uint32_t, float);
typedef QolValue *(*AssignValue)(QolValue *, const QolValue *);
static SpriteExt draw_sprite;
static QolBuiltin run_builtin;
static QolScript symbolize, npc_unlocked;
static AssignValue copy_value;
static int preview_on;
static int list_hidden;
static int preview_hook;
static int codex_names_on, codex_names_hook;
static int keep_localized_npc_title;
typedef unsigned char (*TitleKnown)(const QolValue *);
static TitleKnown recipe_title_known;

static unsigned char show_recipe_title(const QolValue *unlocked) {
    return codex_names_on || recipe_title_known(unlocked);
}

static void draw_faded(void *self, int sprite, float frame, float x, float y, float sx, float sy,
                       float rotation, uint32_t blend, float alpha) {
    if (preview_on && (blend & 0xffffff) == 0) {
        blend = 0xffffff;
        alpha *= 0.65f;
    }
    draw_sprite(self, sprite, frame, x, y, sx, sy, rotation, blend, alpha);
}

static QolValue *list_fog(void *self, void *other, QolValue *result, int argc, int function, QolValue **args) {
    list_hidden = preview_on;
    if (!list_hidden) return run_builtin(self, other, result, argc, function, args);
    QolValue off = qol_bool(0);
    QolValue *plain[] = {&off, args[1], args[2], args[3]};
    return run_builtin(self, other, result, argc, function, plain);
}

static QolValue *list_reset(void *self, void *other, QolValue *result, int argc, int function, QolValue **args) {
    list_hidden = 0;
    return run_builtin(self, other, result, argc, function, args);
}

static void list_sprite(void *self, int sprite, float frame, float x, float y, float sx, float sy,
                        float rotation, uint32_t blend, float alpha) {
    if (list_hidden) {
        blend = 0xffffff;
        alpha *= 0.65f;
    }
    draw_sprite(self, sprite, frame, x, y, sx, sy, rotation, blend, alpha);
}

#define SPRITE(site) {site, sprite_ext, draw_faded}
#define LIST(on, sprite, off) {on, call_builtin, list_fog}, {sprite, sprite_ext, list_sprite}, {off, call_builtin, list_reset}

__declspec(dllexport) double qol_preview_enabled(double enabled) {
    if (!preview_hook) {
        unsigned char *game = qol_current_game();
        const QolGameCall calls[] = {
            // Island checklist, crafting list, ingredients, crafting result.
            SPRITE(0x0996e225), SPRITE(0x09983226), SPRITE(0x09986b86), SPRITE(0x0998875d),
            // Original Codex inspectors.
            SPRITE(0x0100440a), SPRITE(0x010157c0), SPRITE(0x00ff5443),
            SPRITE(0x00fde76e), SPRITE(0x00fe9d8a), SPRITE(0x01033202),
            // Unknown entries only; the original outline fog remains separate.
            LIST(0x00fe4347, 0x00fe4465, 0x00fe46c4),
            LIST(0x00fef30e, 0x00fef42c, 0x00fef68b),
            LIST(0x00ffbf22, 0x00ffc040, 0x00ffc29f),
            LIST(0x0100f654, 0x0100f772, 0x0100f9e9),
            LIST(0x010384a4, 0x010385c2, 0x01038839),
            LIST(0x0101e200, 0x0101e31e, 0x0101ea55),
            {0x0101e5cc, sprite_ext, list_sprite}, // NPC's additional head layer.
        };
        if (!game) preview_hook = -1;
        else {
            draw_sprite = (SpriteExt)(game + sprite_ext);
            run_builtin = (QolBuiltin)(game + call_builtin);
            preview_hook = qol_game_calls_install(game, calls, sizeof calls / sizeof calls[0]) ? 1 : -1;
        }
    }
    preview_on = preview_hook == 1 && enabled != 0;
    return preview_hook;
}

static QolValue *codex_name(void *self, void *other, QolValue *result, int argc, QolValue **args) {
    if (codex_names_on && (args[0]->kind & 0xffffffu) == QOL_STRING)
        return copy_value(result, args[0]);
    return symbolize(self, other, result, argc, args);
}

static QolValue *codex_npc_unlock(void *self, void *other, QolValue *result, int argc, QolValue **args) {
    QolValue *state = npc_unlocked(self, other, result, argc, args);
    const uint32_t kind = state->kind & 0xffffffu;
    keep_localized_npc_title = codex_names_on && (kind == QOL_BOOL || kind == QOL_REAL)
        && state->value.real == 0.0;
    return state;
}

static QolValue *codex_npc_title(QolValue *name, const QolValue *saved_name) {
    // The inspector first resolves npc_get_name in the active language, then
    // overwrites it with the world's saved nickname, which can be in another
    // language. Retain the resolved name for the locked title only.
    if (keep_localized_npc_title) {
        keep_localized_npc_title = 0;
        return name;
    }
    return copy_value(name, saved_name);
}

__declspec(dllexport) double qol_codex_names_enabled(double enabled) {
    if (!codex_names_hook) {
        unsigned char *game = qol_current_game();
        const QolGameCall calls[] = {
            // Only the selected title's string-to-symbol call. The separate
            // description mask in upgrades is left untouched.
            {0x01004550, mask_string, codex_name}, // Enemy
            {0x01015aa1, mask_string, codex_name}, // NPC
            {0x01015099, npc_is_unlocked, codex_npc_unlock}, // Observe the existing check.
            {0x01015a08, assign_value, codex_npc_title}, // Locked NPC title's saved-name override.
            {0x00ff558f, mask_string, codex_name}, // Fish and fishing chest
            {0x00fde8ba, mask_string, codex_name}, // Cooking result
            {0x00fe9eca, mask_string, codex_name}, // Cube recipe
            {0x01033382, mask_string, codex_name}, // Permanent upgrade
            {0x09938d00, mask_string, codex_name},
            {0x09989096, 0x002b80c0, show_recipe_title},
        };
        if (!game) codex_names_hook = -1;
        else {
            symbolize = (QolScript)(game + mask_string);
            npc_unlocked = (QolScript)(game + npc_is_unlocked);
            recipe_title_known = (TitleKnown)(game + 0x002b80c0);
            copy_value = (AssignValue)(game + assign_value);
            codex_names_hook = qol_game_calls_install(game, calls, sizeof calls / sizeof calls[0]) ? 1 : -1;
        }
    }
    codex_names_on = codex_names_hook == 1 && enabled != 0;
    if (!codex_names_on) keep_localized_npc_title = 0;
    return codex_names_hook;
}

enum {
    mob_is_unlocked = 0x010699c0, draw_gui_text = 0x0783c210,
    value_truth = 0x09d24b70, literal_string = 0x09d3efc0,
    find_variable = 0x09df31c0, read_variable = 0x09d41b00, drop_value = 0x00299530
};
typedef unsigned char (*ValueTruth)(const QolValue *);
typedef void (*LiteralString)(QolValue *, const char *);
typedef int (*FindVariable)(void *, const char *);
typedef void (*ReadVariable)(void *, int, int32_t, QolValue *, unsigned char, unsigned char);
typedef void (*DropValue)(QolValue *);

static QolScript mob_unlocked, native_text;
static ValueTruth is_true;
static FindVariable find_member;
static ReadVariable read_member;
static DropValue drop;
static QolValue empty_text = {.kind = QOL_UNDEFINED};
static int codex_clues_hook, codex_clues_on, mob_stats_locked;

static QolValue *codex_upgrade_clue(void *self, void *other, QolValue *result, int argc, QolValue **args) {
    if (!codex_clues_on) return symbolize(self, other, result, argc, args);
    // Called only from the native locked-description mask. It must never
    // copy args[0], which is the upgrade's undiscovered effect.
    QolValue clue = {.kind = QOL_UNDEFINED};
    const int member = find_member(self, "__QOL_LockedUpgradeClue");
    if (member >= 0) read_member(self, member, INT32_MIN, &clue, 0, 0);
    copy_value(result, (clue.kind & 0xffffffu) == QOL_STRING ? &clue : &empty_text);
    drop(&clue);
    return result;
}

static QolValue *codex_mob_unlock(void *self, void *other, QolValue *result, int argc, QolValue **args) {
    QolValue *state = mob_unlocked(self, other, result, argc, args);
    mob_stats_locked = codex_clues_on && !is_true(state);
    return state;
}

static QolValue *codex_mob_stats(void *self, void *other, QolValue *result, int argc, QolValue **args) {
    if (mob_stats_locked) return result;
    return native_text(self, other, result, argc, args);
}

__declspec(dllexport) double qol_codex_clues_enabled(double enabled) {
    if (!codex_clues_hook) {
        unsigned char *game = qol_current_game();
        const QolGameCall calls[] = {
            {0x01033872, mask_string, codex_upgrade_clue},
            {0x0100399c, mob_is_unlocked, codex_mob_unlock},
            // The stock stat and habitat lines emit only question marks when
            // locked. No change to the location hint or defeat progress bar.
            {0x01005079, draw_gui_text, codex_mob_stats},
            {0x01005883, draw_gui_text, codex_mob_stats},
        };
        if (!game) codex_clues_hook = -1;
        else {
            symbolize = (QolScript)(game + mask_string);
            copy_value = (AssignValue)(game + assign_value);
            mob_unlocked = (QolScript)(game + mob_is_unlocked);
            native_text = (QolScript)(game + draw_gui_text);
            is_true = (ValueTruth)(game + value_truth);
            find_member = (FindVariable)(game + find_variable);
            read_member = (ReadVariable)(game + read_variable);
            drop = (DropValue)(game + drop_value);
            codex_clues_hook = qol_game_calls_install(game, calls, sizeof calls / sizeof calls[0]) ? 1 : -1;
            if (codex_clues_hook == 1) ((LiteralString)(game + literal_string))(&empty_text, "");
        }
    }
    codex_clues_on = codex_clues_hook == 1 && enabled != 0;
    if (!codex_clues_on) mob_stats_locked = 0;
    return codex_clues_hook;
}
