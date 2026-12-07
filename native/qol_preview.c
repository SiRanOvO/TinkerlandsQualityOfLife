#include "qol_game_calls.h"
#include "qol_yyc.h"

enum { sprite_ext = 0x09d8f400, call_builtin = 0x09d3f5b0 };

typedef void (*SpriteExt)(void *, int, float, float, float, float, float, float, uint32_t, float);
static SpriteExt draw_sprite;
static QolBuiltin run_builtin;
static int preview_on;
static int list_hidden;
static int preview_hook;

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
