#import <LocalAuthentication/LocalAuthentication.h>

@class TTKTabBarController;

FOUNDATION_EXTERN BOOL KyoTokAuthenticationPolicy(LAContext *context, LAPolicy *policy, BOOL *noDeviceCredential);
FOUNDATION_EXTERN void KyoTokPrivacyTabSelectionDidChange(TTKTabBarController *controller);
FOUNDATION_EXTERN void KyoTokInitPrivacyLock(void);
