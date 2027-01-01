#import <UIKit/UIKit.h>

@interface KyoTokGlassPanel : UIView
+ (void)install;
+ (void)present;
+ (void)dismiss;
+ (void)showToast:(NSString *)message;
+ (void)setLaunchMutePillVisible:(BOOL)visible;
+ (void)setHoldSpeedIndicatorRate:(double)rate visible:(BOOL)visible;
@end
