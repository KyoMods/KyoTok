#import <UIKit/UIKit.h>

@class UTType;

FOUNDATION_EXTERN void KyoTokPickFile(UIViewController *presenter, NSArray<UTType *> *types,
                                    void (^completion)(NSURL *url));
FOUNDATION_EXTERN void KyoTokAnchorPopover(UIPopoverPresentationController *popover,
                                         UIViewController *presenter, UIView *source);
FOUNDATION_EXTERN void KyoTokAfterModalDismisses(UIViewController *modal, dispatch_block_t completion);

@interface KyoTokGlassPanel : UIView
+ (void)install;
+ (void)present;
+ (void)dismiss;
+ (void)showToast:(NSString *)message;
+ (void)setLaunchMutePillVisible:(BOOL)visible;
+ (void)setHoldSpeedIndicatorRate:(double)rate visible:(BOOL)visible;
@end
