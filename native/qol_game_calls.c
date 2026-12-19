#include "qol_game_calls.h"
#include <limits.h>
#include <string.h>
#include <windows.h>

// The YYC call sites are specific to Steam public build 27515571.
enum { game_image_size = 0x099e1000 };

unsigned char *qol_current_game(void) {
    unsigned char *image = (unsigned char *)GetModuleHandleW(NULL);
    const IMAGE_DOS_HEADER *dos = (const IMAGE_DOS_HEADER *)image;
    if (dos->e_magic != IMAGE_DOS_SIGNATURE) return NULL;
    const IMAGE_NT_HEADERS64 *nt = (const IMAGE_NT_HEADERS64 *)(image + dos->e_lfanew);
    if (nt->Signature != IMAGE_NT_SIGNATURE || nt->FileHeader.Machine != IMAGE_FILE_MACHINE_AMD64 ||
        nt->OptionalHeader.SizeOfImage != game_image_size || nt->FileHeader.TimeDateStamp != 0x6b2598f2) return NULL;
    return image;
}

static unsigned char *nearby_page(unsigned char *image, unsigned size) {
    SYSTEM_INFO si;
    GetSystemInfo(&si);
    uintptr_t address = (uintptr_t)image + game_image_size;
    const uintptr_t end = (uintptr_t)image + INT32_MAX;
    const uintptr_t mask = (uintptr_t)si.dwAllocationGranularity - 1;
    while (address < end) {
        MEMORY_BASIC_INFORMATION m;
        if (!VirtualQuery((void *)address, &m, sizeof m)) break;
        const uintptr_t next = (uintptr_t)m.BaseAddress + m.RegionSize;
        address = (address + mask) & ~mask;
        if (m.State == MEM_FREE && address + size <= next) {
            unsigned char *page = VirtualAlloc((void *)address, size, MEM_RESERVE | MEM_COMMIT, PAGE_READWRITE);
            if (page) return page;
        }
        address = next;
    }
    return NULL;
}

static int set_call(unsigned char *site, int32_t displacement) {
    DWORD protection;
    if (!VirtualProtect(site, 5, PAGE_EXECUTE_READWRITE, &protection)) return 0;
    memcpy(site + 1, &displacement, sizeof displacement);
    FlushInstructionCache(GetCurrentProcess(), site, 5);
    VirtualProtect(site, 5, protection, &protection);
    return 1;
}

int qol_game_calls_install(unsigned char *image, const QolGameCall *calls, unsigned count) {
    for (unsigned i = 0; i < count; ++i) {
        const unsigned char *site = image + calls[i].site;
        int32_t delta;
        memcpy(&delta, site + 1, sizeof delta);
        if (site[0] != 0xe8 || (int64_t)calls[i].site + 5 + delta != calls[i].original) return 0;
    }
    unsigned char *page = nearby_page(image, 16 * count);
    if (!page) return 0;
    for (unsigned i = 0; i < count; ++i) {
        // jmp qword ptr [rip+0], followed by the full DLL address.
        unsigned char *stub = page + 16 * i;
        static const unsigned char jump[] = {0xff, 0x25, 0, 0, 0, 0};
        memcpy(stub, jump, sizeof jump);
        memcpy(stub + sizeof jump, &calls[i].replacement, sizeof calls[i].replacement);
    }
    DWORD protection;
    if (!VirtualProtect(page, 16 * count, PAGE_EXECUTE_READ, &protection)) {
        VirtualFree(page, 0, MEM_RELEASE);
        return 0;
    }
    FlushInstructionCache(GetCurrentProcess(), page, 16 * count);
    for (unsigned i = 0; i < count; ++i) {
        unsigned char *site = image + calls[i].site;
        const intptr_t delta = (intptr_t)(page + 16 * i) - (intptr_t)(site + 5);
        if (delta >= INT32_MIN && delta <= INT32_MAX && set_call(site, (int32_t)delta)) continue;
        while (i-- > 0) {
            const int32_t old = (int32_t)((int64_t)calls[i].original - calls[i].site - 5);
            set_call(image + calls[i].site, old);
        }
        VirtualFree(page, 0, MEM_RELEASE);
        return 0;
    }
    return 1;
}
