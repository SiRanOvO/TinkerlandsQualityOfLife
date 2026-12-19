#ifndef QOL_YYC_H
#define QOL_YYC_H

#include <stdint.h>

typedef struct {
    union {
        double real;
        int64_t integer;
        void *pointer;
    } value;
    uint32_t flags, kind;
} QolValue;

typedef QolValue *(*QolScript)(void *, void *, QolValue *, int, QolValue **);
typedef QolValue *(*QolBuiltin)(void *, void *, QolValue *, int, int, QolValue **);

// Shared YYC operations used by both the Codex and the fuel machine.
// The executable check in qol_current_game must pass before resolving them.
enum { find_variable = 0x07192df0, read_variable = 0x070e1720, drop_value = 0x002b2c70 };
typedef int (*FindVariable)(void *, const char *);
typedef void (*ReadVariable)(void *, int, int32_t, QolValue *, unsigned char, unsigned char);
typedef void (*DropValue)(QolValue *);

enum { QOL_REAL = 0, QOL_STRING = 1, QOL_UNDEFINED = 5, QOL_BOOL = 13 };
static inline QolValue qol_real(double n) { return (QolValue){.value.real = n, .kind = QOL_REAL}; }
static inline QolValue qol_bool(int b) { return (QolValue){.value.real = b != 0, .kind = QOL_BOOL}; }

#endif
