// KyoTok — re-signing compatibility: bundle identity spoof, keychain access-group
// fallback, app-group container fallback.
#import <Foundation/Foundation.h>

FOUNDATION_EXTERN NSString * const KyoTokExpectedBundleID;
FOUNDATION_EXTERN BOOL KyoTokBundleIdentityActive(void);
FOUNDATION_EXTERN NSString *KyoTokInstalledBundleID(void);

// Bundle identity only (NSBundle + CF import slots). Exposed so the central init can order it
// before the keychain fix.
FOUNDATION_EXTERN void KyoTokInitBundleIdentity(void);

// Call once at load, before TikTok reads any identity or does network work.
FOUNDATION_EXTERN void KyoTokInitAuthFix(void);
