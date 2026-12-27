#import <UIKit/UIKit.h>

@interface KyoTokGlassPanel : UIView
+ (void)install;
+ (void)present;
+ (void)dismiss;
+ (void)showToast:(NSString *)message;
@end
