%config(generator=internal);
// KyoTok — keychain access-group fallback for re-signed TikTok installs.
// Login stores its session in the keychain under the app's own default access group and under
// TikTok's ByteDance group. A re-signed build (any team other than ByteDance's MJ797D8U6F) cannot
// read that group: every SecItem* call naming it fails with -34018, so the session is never
// saved, each launch logs in again, and the server answers "too many attempts".
//
// The fix, jailbreak-safe (fishhook-style rebind of the app's OWN import slots — never the dyld
// shared cache): wrap the four SecItem functions. TikTok's own query runs FIRST, unchanged; only
// when it fails with -34018 (missing entitlement, or a bad group) is it retried with the access
// group stripped, so the item lands in the app's real default group. On a proper original install
// the first call succeeds and nothing is stripped.
//
// A probe item (thrown away, own service name) reveals the signature's real default group. On a
// re-signed build the ByteDance group never works — every call with it fails -34018 — so the
// access group is stripped PROACTIVELY (no doubled keychain traffic, which could still trip the
// server's rate limit). On the original identity the group is kept.
#import <Foundation/Foundation.h>
#import <Security/Security.h>
#import <os/log.h>
#import "KyoTokRebind.h"

static OSStatus (*gCopy)(CFDictionaryRef, CFTypeRef *);
static OSStatus (*gAdd)(CFDictionaryRef, CFTypeRef *);
static OSStatus (*gUpdate)(CFDictionaryRef, CFDictionaryRef);
static OSStatus (*gDelete)(CFDictionaryRef);
static BOOL gStripAlways = NO;

static CFDictionaryRef KyoKCStripGroup(CFDictionaryRef query) {
    if (!query || !CFDictionaryContainsKey(query, kSecAttrAccessGroup)) return NULL;
    CFMutableDictionaryRef m = CFDictionaryCreateMutableCopy(NULL, 0, query);
    CFDictionaryRemoveValue(m, kSecAttrAccessGroup);
    return m;
}

static BOOL KyoKCGroupFail(OSStatus s) {
    return s == errSecMissingEntitlement || s == errSecParam || s == errSecNoAccessForItem;
}

static OSStatus KyoKCCopy(CFDictionaryRef query, CFTypeRef *result) {
    CFDictionaryRef pre = gStripAlways ? KyoKCStripGroup(query) : NULL;
    OSStatus s = gCopy(pre ? pre : query, result);
    if (pre) CFRelease(pre);
    if (!KyoKCGroupFail(s) || pre) return s;
    CFDictionaryRef q = KyoKCStripGroup(query);
    if (!q) return s;
    OSStatus s2 = gCopy(q, result);
    CFRelease(q);
    return s2 == errSecSuccess ? s2 : s;
}

static OSStatus KyoKCAdd(CFDictionaryRef attrs, CFTypeRef *result) {
    CFDictionaryRef pre = gStripAlways ? KyoKCStripGroup(attrs) : NULL;
    OSStatus s = gAdd(pre ? pre : attrs, result);
    if (pre) CFRelease(pre);
    if (!KyoKCGroupFail(s) || pre) return s;
    CFDictionaryRef q = KyoKCStripGroup(attrs);
    if (!q) return s;
    OSStatus s2 = gAdd(q, result);
    CFRelease(q);
    return s2 == errSecSuccess || s2 == errSecDuplicateItem ? s2 : s;
}

static OSStatus KyoKCUpdate(CFDictionaryRef query, CFDictionaryRef attrs) {
    CFDictionaryRef preQ = gStripAlways ? KyoKCStripGroup(query) : NULL;
    CFDictionaryRef preA = gStripAlways ? KyoKCStripGroup(attrs) : NULL;
    OSStatus s = gUpdate(preQ ? preQ : query, preA ? preA : attrs);
    if (preQ) CFRelease(preQ);
    if (preA) CFRelease(preA);
    if (!KyoKCGroupFail(s) || gStripAlways) return s;
    CFDictionaryRef q = KyoKCStripGroup(query);
    CFDictionaryRef a = KyoKCStripGroup(attrs);
    if (!q && !a) return s;
    OSStatus s2 = gUpdate(q ? q : query, a ? a : attrs);
    if (q) CFRelease(q);
    if (a) CFRelease(a);
    return s2 == errSecSuccess ? s2 : s;
}

static OSStatus KyoKCDelete(CFDictionaryRef query) {
    CFDictionaryRef pre = gStripAlways ? KyoKCStripGroup(query) : NULL;
    OSStatus s = gDelete(pre ? pre : query);
    if (pre) CFRelease(pre);
    if (!KyoKCGroupFail(s) || pre) return s;
    CFDictionaryRef q = KyoKCStripGroup(query);
    if (!q) return s;
    OSStatus s2 = gDelete(q);
    CFRelease(q);
    return s2 == errSecSuccess || s2 == errSecItemNotFound ? s2 : s;
}

void KyoTokInitKeychainFix(void) {
    const char *app = [NSBundle.mainBundle.bundlePath fileSystemRepresentation];
    KyoTokRebinding rb[] = {
        {"SecItemCopyMatching", (void *)KyoKCCopy,   (void **)&gCopy},
        {"SecItemAdd",          (void *)KyoKCAdd,    (void **)&gAdd},
        {"SecItemUpdate",       (void *)KyoKCUpdate, (void **)&gUpdate},
        {"SecItemDelete",       (void *)KyoKCDelete, (void **)&gDelete},
    };
    int slots = KyoTokRebindSymbols(rb, sizeof(rb) / sizeof(rb[0]), app, "KyoTok.dylib");
    // If an image bound a symbol after our first pass (lazy), the originals are still filled by
    // the rebinder; a missing original means that function was not imported, so fall back to the
    // real symbol — the wrapper must never deadlink.
    if (!gCopy)   gCopy   = (void *)SecItemCopyMatching;
    if (!gAdd)    gAdd    = (void *)SecItemAdd;
    if (!gUpdate) gUpdate = (void *)SecItemUpdate;
    if (!gDelete) gDelete = (void *)SecItemDelete;

    // The signature's real identity: the default keychain group is «<team id>.<signed bundle id>».
    // A throw-away item (our own service name) is added without a group and read back.
    NSDictionary *probe = @{ (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
                             (__bridge id)kSecAttrService: @"kyotok.identity.probe",
                             (__bridge id)kSecAttrAccount: @"probe",
                             (__bridge id)kSecValueData: [@"1" dataUsingEncoding:NSUTF8StringEncoding],
                             (__bridge id)kSecReturnAttributes: @YES };
    CFTypeRef attrs = NULL;
    OSStatus ps = gAdd((__bridge CFDictionaryRef)probe, &attrs);
    if (ps == errSecDuplicateItem) {
        NSDictionary *q = @{ (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
                             (__bridge id)kSecAttrService: @"kyotok.identity.probe",
                             (__bridge id)kSecReturnAttributes: @YES };
        ps = gCopy((__bridge CFDictionaryRef)q, &attrs);
    }
    NSString *group = attrs ? ((__bridge NSDictionary *)attrs)[(__bridge id)kSecAttrAccessGroup] : nil;
    if (attrs) CFRelease(attrs);
    // Re-signed (any team but ByteDance's MJ797D8U6F): strip the ByteDance group on every call from now
    // on, so login never trips -34018 (and so no doubled keychain traffic). On the original identity
    // (TrollStore) the group is kept. If the probe could not read a group, assume re-signed: the
    // common install is a re-sign and the group can never be entitled.
    gStripAlways = ![group hasPrefix:@"MJ797D8U6F."];
    os_log(OS_LOG_DEFAULT,
           "KyoTok keychain fix: %d SecItem slots rebound; default group %{public}@%{public}@ — %{public}@",
           slots, group ?: @"(?)",
           group && [group hasPrefix:@"MJ797D8U6F."] ? @" — original TikTok team" : @" — re-signed (another team)",
           gStripAlways ? @"stripping ByteDance keychain group on all calls" : @"keeping original keychain group");
}
