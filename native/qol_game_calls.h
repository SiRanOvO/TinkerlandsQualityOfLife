#ifndef QOL_GAME_CALLS_H
#define QOL_GAME_CALLS_H

#include <stdint.h>

typedef struct {
    uint32_t site;
    uint32_t original;
    void *replacement;
} QolGameCall;

unsigned char *qol_current_game(void);
int qol_game_calls_install(unsigned char *image, const QolGameCall *calls, unsigned count);

#endif
