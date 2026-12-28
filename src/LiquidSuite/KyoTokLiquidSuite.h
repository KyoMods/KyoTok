#import <UIKit/UIKit.h>

FOUNDATION_EXTERN void KyoTokInitLiquidSuite(void);
FOUNDATION_EXTERN id KyoTokLiquidSuiteOverrideForABKey(NSString *key);
FOUNDATION_EXTERN void KyoTokStyleSettingsViewController(UIViewController *vc);
FOUNDATION_EXTERN void KyoTokStyleFeedRightRailView(UIView *container);
FOUNDATION_EXTERN void KyoTokStyleFeedVideoButtonView(UIView *button);
FOUNDATION_EXTERN void KyoTokStyleFeedAvatarView(UIView *avatarView);
FOUNDATION_EXTERN void KyoTokAnimateFeedButtonPress(UIView *button, BOOL pressed);
FOUNDATION_EXTERN void KyoTokTriggerFeedButtonState(UIView *button, BOOL active, BOOL isFavorite, BOOL animated);
FOUNDATION_EXTERN void KyoTokNotifyFeedRailInteraction(void);
FOUNDATION_EXTERN void KyoTokInspectPotentialDrawerVC(UIViewController *vc, UIWindow *window);
FOUNDATION_EXTERN void KyoTokScanWindowForSideDrawer(UIWindow *window);
FOUNDATION_EXTERN id KyoTokReadObjectIvar(id obj, const char *name);
