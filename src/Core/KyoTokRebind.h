// KyoTok — runtime symbol rebinder for the app's own binaries (not the dyld shared cache).
// Same family of trick as the classic "fishhook" technique: walk the loaded dyld images,
// find the non-lazy/lazy symbol pointer slots of each image, rewrite only the import slots
// KyoTok asked for, and keep the original address for the wrapper to call. Never touches
// system frameworks or the shared cache, so it is safe on a non-jailbroken sideload build.
#ifndef KYOTOK_REBIND_H
#define KYOTOK_REBIND_H

#include <stddef.h>

typedef struct {
    // Symbol name without the leading underscore, e.g. "SecItemAdd".
    const char *name;
    // The trampoline to call instead.
    void *replacement;
    // Optional output: receives the address that was bound before the rebind (once).
    void **original;
} KyoTokRebinding;

// Rebinds every loaded image whose path contains `pathNeedle` and does not contain
// `skipNeedle`. Returns the number of slots rewritten. Never fails the caller: any
// per-image problem (missing Mach-O commands, read-only pages) is skipped silently.
int KyoTokRebindSymbols(KyoTokRebinding *rebindings, size_t count, const char *pathNeedle, const char *skipNeedle);

#endif
