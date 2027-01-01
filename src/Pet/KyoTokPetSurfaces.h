#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, KyoTokPetSurfaceKind) {
    KyoTokPetSurfaceLedge,
    KyoTokPetSurfaceTabBar,
    KyoTokPetSurfaceComments,
};

@interface KyoTokPetSurface : NSObject
@property (nonatomic, weak) UIView *view;
@property (nonatomic, weak) CALayer *textLayer;
@property (nonatomic) CGRect localRect;
@property (nonatomic) CGRect sampledFrame;
@property (nonatomic) KyoTokPetSurfaceKind kind;
@property (nonatomic, copy) NSString *text;
@property (nonatomic) NSUInteger lineIndex;
- (CGRect)visibleFrameInHost:(UIView *)host fullFrame:(CGRect *)fullFrame;
@end

void KyoTokPetNoteCommentPanel(UIViewController *controller);
NSArray<KyoTokPetSurface *> *KyoTokPetScanSurfaces(UIView *host);
