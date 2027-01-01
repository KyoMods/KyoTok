#import "KyoTokUI.h"
#import "KyoTokOnboarding.h"
#import "KyoTokHooks.h"
#import "KyoTokPet.h"
#import "KyoTokSettings.h"
#import <QuartzCore/QuartzCore.h>
#import <math.h>
#import <os/log.h>

#pragma mark - Design tokens (single source of truth)

static inline BOOL KyoTokReduceMotion(void) {
    return UIAccessibilityIsReduceMotionEnabled();
}

static inline BOOL KyoTokReduceTransparency(void) {
    return UIAccessibilityIsReduceTransparencyEnabled();
}

static inline BOOL KyoTokIncreaseContrast(void) {
    return UIAccessibilityDarkerSystemColorsEnabled();
}

static inline CGFloat KyoTokHairline(void) {
    return 1.0 / MAX(UIScreen.mainScreen.scale, 1.0);
}

static inline CGFloat KyoTokColorLuminance(UIColor *color) {
    CGFloat r = 0.0, g = 0.0, b = 0.0, a = 0.0;
    if ([color getRed:&r green:&g blue:&b alpha:&a]) {
        return 0.299 * r + 0.587 * g + 0.114 * b;
    }
    return 0.5;
}

FOUNDATION_EXTERN UIColor *KyoTokAccentColor(void);
FOUNDATION_EXTERN UIColor *KyoTokInkOnAccent(UIColor *accent);
FOUNDATION_EXTERN UIColor *KyoTokSwitchTintColor(UIColor *accent);
FOUNDATION_EXTERN UIColor *KyoTokTextPrimary(void);
FOUNDATION_EXTERN UIColor *KyoTokTextSecondary(void);
FOUNDATION_EXTERN UIColor *KyoTokTextMuted(void);
FOUNDATION_EXTERN UIColor *KyoTokSurfaceFill(void);
FOUNDATION_EXTERN UIColor *KyoTokSurfacePressedFill(void);
FOUNDATION_EXTERN UIColor *KyoTokHairlineColor(void);
FOUNDATION_EXTERN UIColor *KyoTokCardBorderColor(void);
FOUNDATION_EXTERN UIFont *KyoTokRoundedFont(CGFloat size, UIFontWeight weight);

FOUNDATION_EXTERN const CGFloat KyoTokSpaceXS;
FOUNDATION_EXTERN const CGFloat KyoTokSpaceSM;
FOUNDATION_EXTERN const CGFloat KyoTokSpaceMD;
FOUNDATION_EXTERN const CGFloat KyoTokSpaceLG;
FOUNDATION_EXTERN const CGFloat KyoTokSpaceXL;
FOUNDATION_EXTERN const CGFloat KyoTokCardRadius;

#pragma mark - Native Liquid Glass effect resolvers

@protocol KyoTokGlassEffectFactory <NSObject>
+ (UIVisualEffect *)effectWithStyle:(NSInteger)style;
@end

@protocol KyoTokGlassEffectConfigurable <NSObject>
@property (nonatomic, copy) UIColor *tintColor;
@property (nonatomic, getter=isInteractive) BOOL interactive;
@end

FOUNDATION_EXTERN UIVisualEffect *KyoTokBackdropGlassEffect(void);
FOUNDATION_EXTERN UIVisualEffect *KyoTokFloatingGlassEffect(BOOL interactive);

#pragma mark - Fluid motion helpers

FOUNDATION_EXTERN UISpringTimingParameters *KyoTokSpringTiming(CGFloat dampingRatio, CGFloat response);
FOUNDATION_EXTERN UICubicTimingParameters *KyoTokEaseOutTiming(void);
FOUNDATION_EXTERN void KyoTokAnimatePressScale(UIView *view, BOOL highlighted, CGFloat pressedScale);
FOUNDATION_EXTERN void KyoTokRunInitialCascade(NSArray<UIView *> *views);
FOUNDATION_EXTERN CGAffineTransform KyoTokAnchoredStartTransform(UIView *sourceView,
                                                                 UIView *targetCard,
                                                                 UIView *hostView,
                                                                 CGFloat startScale,
                                                                 CGFloat offsetFactor);

#pragma mark - Shared surface & control primitives

@interface KyoTokScrollView : UIScrollView
@end

@interface KyoTokCardView : UIView
@end

@interface KyoTokSpringControl : UIControl
@property (nonatomic, assign) CGFloat pressedScale;
@end

@interface KyoTokSpringButton : UIButton
@property (nonatomic, assign) CGFloat pressedScale;
@end

@interface KyoTokAvatarShapePreviewView : UIView
@property (nonatomic, copy) NSString *shapeID;
@property (nonatomic, strong) CAShapeLayer *shapeLayer;
- (instancetype)initWithShapeID:(NSString *)shapeID fillColor:(UIColor *)fillColor strokeColor:(UIColor *)strokeColor;
@end

@class KyoTokSnowCanvasView;

@interface KyoTokBannerView : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, strong) KyoTokSnowCanvasView *snowCanvas;
@property (nonatomic, strong) KyoTokPetView *petView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *versionLabel;
@property (nonatomic, assign) CGPoint lastBrushPoint;
- (void)setAnimating:(BOOL)animating;
- (void)setSnowVisible:(BOOL)visible;
@end

@interface KyoTokToggleRow : UIControl
@property (nonatomic, strong) KyoTokSettingItem *item;
@property (nonatomic, copy) void (^onToggle)(NSString *identifier, BOOL isOn);
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UISwitch *toggleSwitch;
@property (nonatomic, strong) UIView *separatorView;
- (instancetype)initWithItem:(KyoTokSettingItem *)item isOn:(BOOL)isOn showSeparator:(BOOL)showSeparator;
@end

@interface KyoTokNavRow : UIControl
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UILabel *valueLabel;
@property (nonatomic, strong) UIImageView *trailingIcon;
@property (nonatomic) BOOL followsInterfaceStyle;
@property (nonatomic, strong) UIView *separatorView;
- (instancetype)initWithSymbol:(NSString *)symbol
                         title:(NSString *)title
                      subtitle:(NSString *)subtitle
                         value:(NSString *)value
                   valueActive:(BOOL)valueActive
                trailingSymbol:(NSString *)trailingSymbol
                 showSeparator:(BOOL)showSeparator;
@end

@interface KyoTokModalPicker : UIView
@property (nonatomic, strong) NSLayoutConstraint *bodyHeightConstraint;
@property (nonatomic, strong) UIControl *dimView;
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, weak) UIView *sourceView;
@property (nonatomic, strong) UIViewPropertyAnimator *activeAnimator;
@property (nonatomic, assign) BOOL dismissing;
@property (nonatomic) BOOL followsInterfaceStyle;
- (UIView *)setupShellInView:(UIView *)host
                  fromSource:(UIView *)sourceView
                       title:(NSString *)title
                trailingText:(NSString *)trailingText
                 trailingOut:(UILabel * __autoreleasing *)trailingOut
                   footerBtn:(NSString *)footerTitle
                  footerTint:(UIColor *)footerTint
                  bodyHeight:(CGFloat)bodyHeight
                     content:(UIView *)bodyView;
- (void)presentAnimated;
- (void)dismiss;
- (void)dismissWithCompletion:(dispatch_block_t)completion;
@end

@interface KyoTokQuickPicker : KyoTokModalPicker
+ (instancetype)presentInView:(UIView *)host
                   fromSource:(UIView *)sourceView
                  selectedIDs:(NSArray<NSString *> *)selectedIDs
                     onChange:(void (^)(NSArray<NSString *> *selectedIDs))onChange;
@end

@interface KyoTokRegionPicker : KyoTokModalPicker
+ (instancetype)presentInView:(UIView *)host
                   fromSource:(UIView *)sourceView
                 selectedCode:(NSString *)selectedCode
                     onSelect:(void (^)(NSString *code))onSelect;
@end

@interface KyoTokStreakStickerPicker : KyoTokModalPicker
+ (instancetype)presentInView:(UIView *)host
                   fromSource:(UIView *)sourceView
                     onChange:(void (^)(void))onChange;
@end

@interface KyoTokGlassCircleButton : UIControl
@property (nonatomic, strong) UIImageView *iconView;
- (instancetype)initWithSymbol:(NSString *)symbol pointSize:(CGFloat)pointSize label:(NSString *)label;
- (void)setSymbol:(NSString *)symbol pointSize:(CGFloat)pointSize label:(NSString *)label animated:(BOOL)animated;
@end

@interface KyoTokOverlayWindow : UIWindow
@end

@interface KyoTokOverlayController : UIViewController
@end

@interface KyoTokTabGlassPreviewView : UIView <UIGestureRecognizerDelegate>
- (void)refreshAnimated:(BOOL)animated;
@end

@interface KyoTokGlassPanel () <UIGestureRecognizerDelegate>
@property (nonatomic, assign) BOOL panelVisible;
@property (nonatomic, assign) BOOL hasPresentedOnce;
@property (nonatomic, copy) NSString *activeSectionID;
@property (nonatomic, weak) UIView *floatingToggle;
@property (nonatomic, weak) KyoTokPetView *overlayPetView;
@property (nonatomic, strong) KyoTokBannerView *bannerView;
@property (nonatomic, strong) KyoTokTabGlassPreviewView *tabGlassPreview;
@property (nonatomic, strong) UILabel *radiusValueLabel;
@property (nonatomic, strong) UILabel *pillAlphaValueLabel;
@property (nonatomic, strong) UILabel *tintAlphaValueLabel;
@property (nonatomic, weak) UIView *pillAlphaRowView;
@property (nonatomic, weak) UIView *tintAlphaRowView;
@property (nonatomic, strong) KyoTokGlassCircleButton *closeButton;
@property (nonatomic, strong) KyoTokGlassCircleButton *addButton;
@property (nonatomic, strong) UIVisualEffectView *glassView;
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIStackView *contentStack;
@property (nonatomic, strong) NSLayoutConstraint *contentWidthConstraint;
@property (nonatomic, strong) UIViewPropertyAnimator *panelAnimator;
@property (nonatomic, strong) UIPanGestureRecognizer *swipeBackPan;
@property (nonatomic, strong) NSMutableArray<UIView *> *cascadeViews;
@property (nonatomic, strong) NSMutableDictionary<NSString *, KyoTokNavRow *> *sectionRowsByID;
- (void)setVisible:(BOOL)visible animated:(BOOL)animated;
- (void)navigateToSectionID:(NSString *)sectionID animated:(BOOL)animated;
- (void)handleSectionRowTap:(KyoTokNavRow *)sender;
- (void)handleSpeedChipTap:(UIButton *)sender;
- (void)handleHoldSpeedChipTap:(UIButton *)sender;
- (void)handleEditFeedStopWordsTap;
- (void)handleFeedMaxDurationChipTap:(UIButton *)sender;
- (void)handleHideSlideshowsChanged:(UISwitch *)sender;
- (void)openRegionPicker:(UIView *)sender;
- (void)openStreakStickerPicker:(UIView *)sender;
- (void)handleRenewStreaksNowTap;
- (void)handleVisualStreakDaysTap:(UIButton *)sender;
- (void)handleVisualStreakModeTap:(UIButton *)sender;
- (void)handleMarkAllReadTap;
- (void)handleAvatarShapeTap:(UIControl *)sender;
- (void)handleAppIconTileTap:(UIControl *)sender;
- (void)handlePetTileTap:(UIControl *)sender;
- (void)handleProfileEffectTileTap:(UIControl *)sender;
- (void)handleNickGradientTileTap:(UIControl *)sender;
- (void)handleNickGradientScopeTap:(UIButton *)sender;
- (void)handleCustomNickGradientTap;
- (void)handleClearSavedDMsTap;
- (void)handleSavedDMsTap;
@property (nonatomic, weak) KyoTokNavRow *screenTimeRow;
- (void)handleScreenTimeLimitTap;
- (void)handleSettingsExportTap:(UIControl *)sender;
- (void)handleSettingsImportTap;
- (void)handleAccentSwatchTap:(UIButton *)sender;
- (void)handleLanguageSegmentTap:(UIButton *)sender;
- (void)handleShowOnboardingTap;
- (void)handleResetTap;
- (void)openQuickPicker;
- (void)handleLiquidSuiteExpandTap;
- (void)handleLiquidSuiteMasterChanged:(UISwitch *)sender;
- (void)openTabGlassConfigurator;
- (void)handleTabGlassEnableTap;
- (void)handleTabGlassStyleTap:(UIButton *)sender;
- (void)handleTabGlassThemeTap:(UIButton *)sender;
- (void)handleTabGlassAutoFitChanged:(UISwitch *)sender;
- (void)handleTabGlassShadowChanged:(UISwitch *)sender;
- (void)handleTabGlassRadiusChanged:(UISlider *)sender;
- (void)handleTabGlassPillChanged:(UISwitch *)sender;
- (void)handleTabGlassPillAlphaChanged:(UISlider *)sender;
- (void)handleTabGlassTintTap:(UIButton *)sender;
- (void)handleTabGlassTintAlphaChanged:(UISlider *)sender;
- (void)handleTabGlassResetTap;
@end

@interface KyoTokGlassPanel (Sections)
- (void)rebuildContent;
@end
