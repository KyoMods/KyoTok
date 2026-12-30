%config(generator=internal);
// KyoTok — Runtime bundle identity compatibility for re-signed / renamed installs.
// TikTok checks its own CFBundleIdentifier in multiple places (login, feed, IM, AB config).
// Installed under a different bundle id (or a different team) those reads stop matching the
// identity the servers (and the app's own A/B + security layers) expect: network calls start
// failing right after sign-in. We answer the *official* id for the main bundle only: the
// signature, entitlements and the on-disk Info.plist are never modified.
//
// Two layers, both safe on a non-jailbroken sideload:
//   1. Objective-C %hook on NSBundle for the main bundle's identifier/info reads.
//   2. fishhook-style rebind of TikTok's own import slots for CFBundleGetIdentifier /
//      CFBundleGetInfoDictionary / CFBundleGetValueForInfoDictionaryKey (CoreFoundation itself
//      in the dyld shared cache is never patched).
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <objc/runtime.h>
#import <os/log.h>
#import "KyoTokAuthFix.h"
#import "KyoTokRebind.h"

NSString * const KyoTokExpectedBundleID = @"com.zhiliaoapp.musically";

static NSBundle *gIdentityBundle;
static CFBundleRef gIdentityCFBundle;
static CFDictionaryRef gIdentityCFInfo;
static NSString *gInstalledBundleID;
static BOOL gBundleIdentityActive = NO;

static CFStringRef (*gBundleIdentifier)(CFBundleRef) = CFBundleGetIdentifier;
static CFTypeRef (*gBundleValue)(CFBundleRef, CFStringRef) = CFBundleGetValueForInfoDictionaryKey;
static CFDictionaryRef (*gBundleInfo)(CFBundleRef) = CFBundleGetInfoDictionary;

NSString *KyoTokInstalledBundleID(void) { return gInstalledBundleID; }
BOOL KyoTokBundleIdentityActive(void) { return gBundleIdentityActive; }

// Returns a dictionary whose CFBundleIdentifier is the official TikTok id.
// The original dictionary is returned untouched when it already matches (no copy, no alloc).
static NSDictionary *KyoTokIdentityInfo(NSDictionary *info) {
    if (!info) return nil;
    if ([info[@"CFBundleIdentifier"] isEqual:KyoTokExpectedBundleID]) return info;
    NSMutableDictionary *copy = [info mutableCopy];
    copy[@"CFBundleIdentifier"] = KyoTokExpectedBundleID;
    return copy;
}

static CFStringRef KyoTokCFBundleIdentifier(CFBundleRef bundle) {
    if (bundle == gIdentityCFBundle) return (__bridge CFStringRef)KyoTokExpectedBundleID;
    return gBundleIdentifier(bundle);
}

static CFTypeRef KyoTokCFBundleValue(CFBundleRef bundle, CFStringRef key) {
    if (bundle == gIdentityCFBundle && key && CFEqual(key, CFSTR("CFBundleIdentifier")))
        return (__bridge CFStringRef)KyoTokExpectedBundleID;
    return gBundleValue(bundle, key);
}

static CFDictionaryRef KyoTokCFBundleInfo(CFBundleRef bundle) {
    // Get-rule result: retained for the process lifetime, never a temporary autoreleased copy.
    if (bundle == gIdentityCFBundle && gIdentityCFInfo) return gIdentityCFInfo;
    return gBundleInfo(bundle);
}

%group KyoTokBundleIdentityHooks

%hook NSBundle

- (NSString *)bundleIdentifier {
    if (self == gIdentityBundle) return KyoTokExpectedBundleID;
    return %orig;
}

- (id)objectForInfoDictionaryKey:(NSString *)key {
    if (self == gIdentityBundle && [key isEqualToString:@"CFBundleIdentifier"])
        return KyoTokExpectedBundleID;
    return %orig;
}

- (NSDictionary *)infoDictionary {
    NSDictionary *info = %orig;
    return self == gIdentityBundle ? KyoTokIdentityInfo(info) : info;
}

- (NSDictionary *)localizedInfoDictionary {
    NSDictionary *info = %orig;
    return (self == gIdentityBundle && info) ? KyoTokIdentityInfo(info) : info;
}

%end

%end

void KyoTokInitBundleIdentity(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSBundle *main = NSBundle.mainBundle;
        // Read the installed identity from disk, bypassing any hook chain (safe to re-enter).
        NSDictionary *disk = [NSDictionary dictionaryWithContentsOfFile:
            [main.bundlePath stringByAppendingPathComponent:@"Info.plist"]];
        NSString *installed = [disk[@"CFBundleIdentifier"] isKindOfClass:NSString.class]
            ? disk[@"CFBundleIdentifier"] : nil;
        gInstalledBundleID = [installed copy];
        // Only TikTok's own main bundle is mapped; other apps / extensions keep their ids.
        if (!installed.length || ![disk[@"CFBundleExecutable"] isEqualToString:@"TikTok"]) return;

        gIdentityBundle = main;
        gIdentityCFBundle = CFBundleGetMainBundle();
        if (gIdentityCFBundle) {
            NSDictionary *cfInfo = KyoTokIdentityInfo((__bridge NSDictionary *)gBundleInfo(gIdentityCFBundle));
            if (cfInfo) gIdentityCFInfo = CFBridgingRetain(cfInfo);
        }
        gBundleIdentityActive = YES;
        %init(KyoTokBundleIdentityHooks);

        // Rebind app import slots only; never inline-patch CoreFoundation/shared cache.
        KyoTokRebinding rb[] = {
            {"CFBundleGetIdentifier", (void *)KyoTokCFBundleIdentifier, NULL},
            {"CFBundleGetValueForInfoDictionaryKey", (void *)KyoTokCFBundleValue, NULL},
            {"CFBundleGetInfoDictionary", (void *)KyoTokCFBundleInfo, NULL},
        };
        int slots = KyoTokRebindSymbols(rb, sizeof(rb) / sizeof(rb[0]),
                                        main.bundlePath.fileSystemRepresentation, "KyoTok.dylib");
        os_log(OS_LOG_DEFAULT,
               "KyoTok bundle identity: installed=%{public}@ runtime=%{public}@ CF slots=%d",
               installed, KyoTokExpectedBundleID, slots);
    });
}
