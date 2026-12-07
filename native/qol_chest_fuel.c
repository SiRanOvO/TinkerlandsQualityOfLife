#include "qol_game_calls.h"
#include "qol_yyc.h"
#include <string.h>

enum { particle_at = 0x011975f0, spawn_mob = 0x0118a810 };

typedef QolValue *(*CallMethod)(void *, void *, QolValue *, int, QolValue *, QolValue **);
typedef int (*FindDynamicVariable)(void *, const char *);
typedef void (*ReadVariable)(void *, int, int32_t, QolValue *, unsigned char, unsigned char);
typedef void (*DropValue)(QolValue *);

static unsigned char *image;
static QolScript original_particle, original_spawn;
static int fuel_hook, fuel_on;
static struct {
    const unsigned char *frame;
    QolValue x, y, region;
} machine;

static int charge_chests(void *self, void *other, QolValue **args) {
    void *global;
    memcpy(&global, image + 0x0bea57f0, sizeof global);
    FindDynamicVariable find = (FindDynamicVariable)(image + 0x09df31c0);
    ReadVariable read = (ReadVariable)(image + 0x09d41b00);
    CallMethod invoke = (CallMethod)(image + 0x09d3f6e0);
    DropValue drop = (DropValue)(image + 0x00299530);
    QolValue callback = {.kind = QOL_UNDEFINED}, paid = {.kind = QOL_UNDEFINED};
    const int id = find(global, "__QOL_ChestFuelPay");
    read(global, id, INT32_MIN, &callback, 0, 0);
    if (callback.kind == 6) invoke(self, other, &paid, 4, &callback, args);
    const int success = (paid.kind == QOL_BOOL || paid.kind == QOL_REAL) && paid.value.real == 1.0;
    drop(&paid);
    drop(&callback);
    return success;
}

QolValue *qol_fuel_particle(void *self, void *other, QolValue *result, int argc, QolValue **args,
                            const unsigned char *frame) {
    if (fuel_on) {
        machine.frame = frame;
        machine.x = *args[1];
        machine.y = *args[2];
        machine.region = args[5]->kind == 10 ? qol_real((double)args[5]->value.integer) : *args[5];
    }
    return original_particle(self, other, result, argc, args);
}

QolValue *qol_fuel_spawn(void *self, void *other, QolValue *result, int argc, QolValue **args,
                         const unsigned char *frame) {
    if (fuel_on && machine.frame == frame) {
        // The original consumes backpack fuel before building create_mob's seventh argument.
        machine.frame = NULL;
        if (args[6]->kind == QOL_BOOL && args[6]->value.real == 1.0) {
            QolValue x = machine.x, y = machine.y, region = machine.region, cost;
            memcpy(&cost, frame + 0x250, sizeof cost);
            QolValue *request[] = {&x, &y, &region, &cost};
            if (charge_chests(self, other, request)) {
                QolValue funded = qol_bool(0);
                QolValue *native_args[7];
                memcpy(native_args, args, sizeof native_args);
                native_args[6] = &funded;
                return original_spawn(self, other, result, argc, native_args);
            }
        }
    }
    return original_spawn(self, other, result, argc, args);
}

// Defined in qol_chest_fuel_entry.S, including Windows unwind records.
void qol_capture_machine(void);
void qol_fund_spawn(void);

__declspec(dllexport) double qol_chest_fuel_enabled(double enabled) {
    if (!fuel_hook) {
        image = qol_current_game();
        const QolGameCall calls[] = {
            {0x095e129a, particle_at, qol_capture_machine},
            {0x095e180f, spawn_mob, qol_fund_spawn},
        };
        if (!image) fuel_hook = -1;
        else {
            original_particle = (QolScript)(image + particle_at);
            original_spawn = (QolScript)(image + spawn_mob);
            fuel_hook = qol_game_calls_install(image, calls, sizeof calls / sizeof calls[0]) ? 1 : -1;
        }
    }
    fuel_on = fuel_hook == 1 && enabled != 0;
    if (!fuel_on) machine.frame = NULL;
    return fuel_hook;
}
