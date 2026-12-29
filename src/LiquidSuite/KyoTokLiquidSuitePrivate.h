#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <os/log.h>
#import "KyoTokLiquidSuite.h"
#import "KyoTokSettings.h"
#import "KyoTokUI.h"

#pragma mark - Private TikTok 48.2.0 interfaces (bracket messaging only)

@protocol KyoTokSuiteGlassFactory <NSObject>
+ (UIVisualEffect *)effectWithStyle:(NSInteger)style;
@end

@protocol KyoTokSuiteGlassConfigurable <NSObject>
@property (nonatomic, copy) UIColor *tintColor;
@property (nonatomic, getter=isInteractive) BOOL interactive;
@end

@interface AWEAwemeManager : NSObject
+ (void)requestAwemeItemWithID:(NSString *)awemeID completion:(void (^)(id aweme, NSError *error))completion;
@end

@interface AWEUserManager : NSObject
+ (instancetype)sharedInstance;
+ (instancetype)sharedManager;
- (id)currentLoginUser;
- (id)currentUser;
@end

@interface AWELoginService : NSObject
+ (instancetype)sharedInstance;
- (id)currentUser;
@end

@interface TTKProfileBackGroundComponent : NSObject
- (BOOL)shouldComponentShow;
- (id)currentHideStateChangeReasons;
@end

@interface TTKProfileBackgroundView : UIView
@end

@interface ACCRecordTorchServiceImplNew : NSObject
- (BOOL)p_isFillLightPanelEnabled;
- (BOOL)p_useNewSelfieFillLight;
@end

@interface TTKCIShareABRepostText : NSObject
+ (BOOL)addTextEnabled;
@end

@interface TTKCIShareABExposeRepostButton : NSObject
+ (BOOL)enableSelfRepost;
@end

@interface TTKRepostlongPressLikeToRepostConfig : NSObject
+ (BOOL)enable;
+ (BOOL)isOnLowDeviceEnabled;
@end

@interface TTKUpvoteConfigImpl : NSObject
- (BOOL)canCreateRepostWithAvailabilityCheckerModel:(id)model;
@end

@interface TTKABTest : NSObject
+ (long long)enableCommentRepost;
+ (BOOL)commentRepostEnabledAnyMode;
+ (BOOL)fwtfRepostInteractionEnabled;
+ (BOOL)friendsV3EnableRepostCommentInput;
+ (BOOL)friendsTabRepostMixInteractionEnable;
@end

@interface KyoTokRepostPublicInteractExp : NSObject
+ (BOOL)enableQuickEmojiBar;
+ (BOOL)enableReplyMention;
+ (BOOL)enableZeroReplyGuide;
+ (BOOL)enablePanelSwipeDismiss;
+ (BOOL)enableNoticeQuickAction;
@end

@interface TTKVisualSearchFullSizeElement : NSObject
@end

@interface TTKVisualSearchTipsContainerView : UIView
@end

@interface TTKVisualSearchPhotoSearchTipsView : UIView
@end

@interface TTKUpvoteBubbleElementWhiteWhoRepostedView : UIView
@end

@interface TTKUpvoteBubbleElementWhiteGuideView : UIView
@end

@interface RepostNewStyleBubbleContentView : UIView
- (UIView *)repostPillButtonView;
- (UIView *)noteGuideBubbleView;
@end

@interface RepostNoteGuideBubbleView : UIView
@end

@interface TTKCommentPanelViewController : UIViewController
@end

@interface KyoTokCommentTextBgView : UIView
@end

@interface TTKCommentPanelFakeInputBarView : UIView
@end

@interface AWESharePanelViewController : UIViewController
@end

@interface TUXActionSheetViewController : UIViewController
@end

@interface AWEIMMessageListViewController : UIViewController
@end

@interface TTKFeedTopTabView : UIView
@end

@interface AWESearchBar : UISearchBar
@end

@interface TTKInboxListViewController : UIViewController
@end

@interface TTKProfileHeaderActionBarView : UIView
@end

@interface TTKCVStack : UIView
@end

@interface TTKProfileMenuCollectionCell : UICollectionViewCell
@end

@interface TTKProfileMenuCell : UIView
@end

@interface _UIReplicantView : UIView
@end

@interface TTKProfileHomeViewController : UIViewController
@end

@interface TUXMenu : UIViewController
@end

@interface AWECommentListHeaderView : UIView
@end

@interface ChatInputViewController : UIViewController
@end

@interface ChatInputPlainContainerView : UIView
@end

@interface ChatInputStageView : UIView
@end

@interface TTKInboxNavBarWidget : UIView
@end

@interface TTKInboxWidgetViewController : UIViewController
@end

@interface DMInboxFilterTabCell : UICollectionViewCell
@end

@interface TTKProfileTabBarView : UIView
@end

@interface TTKProfileHeaderView : UIView
@end

@interface TikTokFeedTabControl : UIView
@end

@interface TTKFeedTabCornerItemView : UIView
@end

@interface TTKFeedTakoEntranceButton : UIView
@end

@interface TTKFavoriteAnimationNativeView : UIView
- (void)updateImagesForFavorited:(BOOL)favorited;
- (void)playFavoriteAnimationWithCompletion:(void (^)(void))completion;
- (void)playUnfavoriteAnimationWithCompletion:(void (^)(void))completion;
@end


#pragma mark - Shared Liquid Suite internal helpers

FOUNDATION_EXTERN const void *KyoTokSuiteGlassViewKey;
FOUNDATION_EXTERN const void *KyoTokSuiteClearedFillKey;
FOUNDATION_EXTERN const void *KyoTokSuiteIsGlassTagKey;

FOUNDATION_EXTERN id KyoTokSafeValue(id obj, NSString *key);
FOUNDATION_EXTERN id KyoTokReadObjectIvar(id obj, const char *name);

FOUNDATION_EXTERN BOOL KyoTokSuiteHasNativeGlass(void);
FOUNDATION_EXTERN CGFloat KyoTokSuiteLuminance(UIColor *color);
FOUNDATION_EXTERN UIColor *KyoTokSuiteActiveAccentColor(void);
FOUNDATION_EXTERN UIVisualEffect *KyoTokSuiteMakeGlassEffect(BOOL clearStyle, BOOL interactive, UIColor *tint);
FOUNDATION_EXTERN void KyoTokSaveViewStyleIfNeeded(UIView *view);
FOUNDATION_EXTERN void KyoTokRestoreViewStyleIfNeeded(UIView *view);
FOUNDATION_EXTERN UIVisualEffectView *KyoTokApplyGlassBackdrop(UIView *host,
                                                              CGFloat cornerRadius,
                                                              CACornerMask maskedCorners,
                                                              BOOL clearStyle,
                                                              BOOL interactive,
                                                              UIColor *tint,
                                                              BOOL clearHostFill);
FOUNDATION_EXTERN void KyoTokUpdateGlassBackdropFrame(UIVisualEffectView *glass,
                                                      CGRect frame,
                                                      CGFloat cornerRadius,
                                                      CACornerMask maskedCorners);
FOUNDATION_EXTERN UIVisualEffectView *KyoTokApplySmokedSheetBackdrop(UIView *host,
                                                                     CGFloat cornerRadius,
                                                                     CACornerMask maskedCorners,
                                                                     BOOL lightMode,
                                                                     CGFloat scrimAlpha,
                                                                     BOOL clearHostFill);
FOUNDATION_EXTERN void KyoTokApplyGlassToRepostBubble(UIView *bubbleView);
FOUNDATION_EXTERN void KyoTokApplyGlassToSheetVC(UIViewController *vc, NSString *subKey, CGFloat radius);
FOUNDATION_EXTERN void KyoTokClearScrollAndCellFills(UIView *root, NSInteger depth, BOOL clear);

#pragma mark - Side Drawer internal helpers & init

FOUNDATION_EXTERN void KyoTokApplyChatGPTSideDrawer(UIView *drawer, UIViewController *ownerVC);
FOUNDATION_EXTERN UIView *KyoTokFindSideDrawerPanel(UIView *root, CGSize winSize);
FOUNDATION_EXTERN void KyoTokInitSideDrawerHooks(void);

#pragma mark - Profile Banner internal init

FOUNDATION_EXTERN void KyoTokInitProfileBannerHooks(void);
