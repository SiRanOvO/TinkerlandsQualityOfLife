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

enum { QOL_REAL = 0, QOL_STRING = 1, QOL_UNDEFINED = 5, QOL_BOOL = 13 };
static inline QolValue qol_real(double n) { return (QolValue){.value.real = n, .kind = QOL_REAL}; }
static inline QolValue qol_bool(int b) { return (QolValue){.value.real = b != 0, .kind = QOL_BOOL}; }

#endif
