%config(generator=internal);
// KyoTok — app-group storage fallback for re-signed TikTok installs.
// TikTok keeps shared state in the app group group.com.zhiliaoapp.shared. Installed under
// another team/bundle id, the app is not a member of that group: the lookup returns nil and
// callers that assume a real directory crash or silently lose state. This only steps in when
// the real lookup fails, and only for TikTok's own group; it hands back a real directory inside
// the app's own container.
#import <Foundation/Foundation.h>
#import <os/log.h>
#import "KyoTokAuthFix.h"

%group KyoTokAuthFixHooks

%hook NSFileManager

- (NSURL *)containerURLForSecurityApplicationGroupIdentifier:(NSString *)identifier {
    NSURL *url = %orig;
    if (url) return url;
    // Only TikTok's known shared container gets a local fallback. FileProvider and other system
    // clients must keep their real result, including nil.
    if (![identifier isEqualToString:@"group.com.zhiliaoapp.shared"]) return url;
    @try {
        NSURL *base = [self URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
        if (!base) return url;
        NSURL *fallback = [base URLByAppendingPathComponent:@"KyoTokGroupFallback" isDirectory:YES];
        [self createDirectoryAtURL:fallback withIntermediateDirectories:YES attributes:nil error:nil];
        return fallback;
    } @catch (__unused NSException *e) {
        return url;
    }
}

%end

%end

// Declared in KyoTokKeychainFix.x; kept extern here so the central init can call it without
// importing the .x (Logos .x files are not headers).
FOUNDATION_EXTERN void KyoTokInitKeychainFix(void);

void KyoTokInitAuthFix(void) {
    KyoTokInitBundleIdentity();
    KyoTokInitKeychainFix();
    %init(KyoTokAuthFixHooks);
    os_log(OS_LOG_DEFAULT, "KyoTok auth fix: app-group fallback installed");
}
