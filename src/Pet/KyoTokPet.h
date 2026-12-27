#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, KyoTokPetMode) {
    KyoTokPetModeBanner = 0,
    KyoTokPetModeOverlay = 1,
};

@interface KyoTokPetPreviewView : UIView
- (instancetype)initWithPetID:(NSString *)petID;
- (void)setPetID:(NSString *)petID;
- (void)refreshAccent;
@end

@interface KyoTokPetView : UIView
@property (nonatomic, assign, readonly) KyoTokPetMode mode;
/// Optional callback (banner mode) returning the floor Y coordinate in superview coordinates for a given X.
@property (nonatomic, copy) CGFloat (^surfaceYAtX)(CGFloat x);
/// Called when the overlay pet wakes, naps, or gets petted.
- (instancetype)initWithMode:(KyoTokPetMode)mode;
- (void)setRunning:(BOOL)running;
- (void)refreshAppearance;
- (void)triggerHappyBurst;
- (void)nudgeAtPointInSuperview:(CGPoint)point;
- (void)clampToSuperviewAnimated:(BOOL)animated;
@end
