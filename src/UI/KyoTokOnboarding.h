#import <UIKit/UIKit.h>

@interface KyoTokOnboardingView : UIView
+ (instancetype)presentInView:(UIView *)host onComplete:(void (^)(void))onComplete;
@end
