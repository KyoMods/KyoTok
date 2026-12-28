#import <UIKit/UIKit.h>

@interface KyoTokProfileEffectView : UIView
- (void)setEffectID:(NSString *)effectID;
- (void)setAnimating:(BOOL)animating;
@end

FOUNDATION_EXTERN void KyoTokAttachProfileEffectToVC(UIViewController *vc);
FOUNDATION_EXTERN void KyoTokLayoutProfileEffectInVC(UIViewController *vc);
FOUNDATION_EXTERN void KyoTokSetProfileEffectActiveForVC(UIViewController *vc, BOOL active);
