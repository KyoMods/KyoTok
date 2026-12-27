%config(generator=internal);
#import "KyoTokHooksPrivate.h"

#pragma mark - Native UIGlassEffect floating tab bar capsule (iOS 26+)

@protocol KyoTokTabGlassEffectFactory <NSObject>
+ (UIVisualEffect *)effectWithStyle:(NSInteger)style;
@end

@protocol KyoTokTabGlassEffectConfigurable <NSObject>
@property (nonatomic, copy) UIColor *tintColor;
@property (nonatomic, getter=isInteractive) BOOL interactive;
@end

static const void *KyoTokTabBarGlassStateKey = &KyoTokTabBarGlassStateKey;
static BOOL KyoTokUpdatingTabBarGlassBg = NO;

@interface KyoTokTabBarGlassState : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) TTKTabBar *tabBar;
@property (nonatomic, strong) UIView *shadowHost;
@property (nonatomic, strong) UIVisualEffectView *glassView;
@property (nonatomic, strong) UIView *tintView;
@property (nonatomic, strong) UIView *pillView;
@property (nonatomic, strong) UIPanGestureRecognizer *pillPanGesture;
@property (nonatomic, strong) UIViewPropertyAnimator *pillAnimator;
@property (nonatomic, copy) NSString *appliedEffectKey;
@property (nonatomic, strong) NSHashTable<UIView *> *hiddenChromeViews;
@property (nonatomic, strong) NSMapTable<UIView *, NSValue *> *savedButtonFrames;
@property (nonatomic, weak) UIView *pendingSelectedButton;
@property (nonatomic, strong) UIColor *savedBackgroundColor;
@property (nonatomic, assign) BOOL didModifyChrome;
@property (nonatomic, assign) BOOL savedClipsToBounds;
@property (nonatomic, assign) BOOL hasPlacedPill;
@property (nonatomic, assign) BOOL isDraggingPill;
@property (nonatomic, assign) NSInteger dragHoverIndex;
@property (nonatomic, assign) NSInteger lastSelectedIndex;
@property (nonatomic, assign) CGRect lastCapsuleFrame;
@property (nonatomic, assign) NSUInteger notedButtonCount;
@property (nonatomic, assign) BOOL hasNativeSlots;
- (void)handlePillPan:(UIPanGestureRecognizer *)pan;
@end

static BOOL KyoTokTabBarGlassAllowed(void);
static BOOL KyoTokViewIsTabButton(UIView *view);
static void KyoTokApplyTabBarGlass(TTKTabBar *tabBar, BOOL animated);

static NSArray<UIView *> *KyoTokSortedVisibleTabButtons(TTKTabBar *tabBar, KyoTokTabBarGlassState *state) {
    NSMutableArray<UIView *> *buttons = [NSMutableArray array];
    for (UIView *sub in tabBar.subviews) {
        if (sub == state.shadowHost || sub == state.glassView) continue;
        if (KyoTokViewIsTabButton(sub) && !sub.hidden && sub.alpha > 0.01 && CGRectGetWidth(sub.frame) > 10.0) {
            [buttons addObject:sub];
        }
    }
    [buttons sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
        CGFloat ax = CGRectGetMinX(a.frame);
        CGFloat bx = CGRectGetMinX(b.frame);
        if (ax < bx) return NSOrderedAscending;
        if (ax > bx) return NSOrderedDescending;
        return NSOrderedSame;
    }];
    return buttons;
}

static NSInteger KyoTokNearestSelectableTabIndex(NSArray<UIView *> *buttons,
                                                   CGFloat targetCenterXInGlass,
                                                   CGFloat capsuleWidth) {
    if (buttons.count == 0) return -1;
    CGFloat slotW = capsuleWidth / (CGFloat)buttons.count;
    NSInteger bestIdx = -1;
    CGFloat bestDist = CGFLOAT_MAX;
    for (NSUInteger i = 0; i < buttons.count; i++) {
        NSString *clsName = NSStringFromClass([buttons[i] class]);
        if ([clsName isEqualToString:@"AWETabBarPlusButton"]) continue;
        CGFloat center = ((CGFloat)i + 0.5) * slotW;
        CGFloat dist = fabs(center - targetCenterXInGlass);
        if (dist < bestDist) {
            bestDist = dist;
            bestIdx = (NSInteger)i;
        }
    }
    return bestIdx;
}

@implementation KyoTokTabBarGlassState

- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    _hiddenChromeViews = [NSHashTable weakObjectsHashTable];
    _savedButtonFrames = [NSMapTable weakToStrongObjectsMapTable];
    _lastSelectedIndex = -1;
    _dragHoverIndex = -1;
    _lastCapsuleFrame = CGRectZero;
    return self;
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    TTKTabBar *tb = self.tabBar;
    if (!tb || !KyoTokTabBarGlassAllowed() || CGRectIsEmpty(self.lastCapsuleFrame)) return NO;
    CGPoint pt = [gestureRecognizer locationInView:tb];
    return CGRectContainsPoint(CGRectInset(self.lastCapsuleFrame, -4.0, -8.0), pt);
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    return NO;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    TTKTabBar *tb = self.tabBar;
    if (!tb || !KyoTokTabBarGlassAllowed() || CGRectIsEmpty(self.lastCapsuleFrame)) return NO;
    if ([otherGestureRecognizer isKindOfClass:[UIPanGestureRecognizer class]] &&
        otherGestureRecognizer.view != tb &&
        ![otherGestureRecognizer.view isDescendantOfView:tb]) {
        CGPoint pt = [otherGestureRecognizer locationInView:tb];
        if (CGRectContainsPoint(CGRectInset(self.lastCapsuleFrame, -4.0, -8.0), pt)) {
            return YES;
        }
    }
    return NO;
}

- (void)handlePillPan:(UIPanGestureRecognizer *)pan {
    TTKTabBar *tb = self.tabBar;
    if (!tb || !self.glassView || !self.pillView || !KyoTokTabBarGlassAllowed()) return;
    if (![KyoTokSettings tabGlassPillEnabled]) return;

    NSArray<UIView *> *buttons = KyoTokSortedVisibleTabButtons(tb, self);
    if (buttons.count == 0) return;

    CGRect capFrame = self.glassView.bounds;
    CGFloat capW = CGRectGetWidth(capFrame);
    CGFloat capH = CGRectGetHeight(capFrame);
    CGFloat slotW = capW / (CGFloat)buttons.count;
    CGFloat pillW = MAX(32.0, slotW - 8.0);
    CGFloat pillH = MAX(32.0, capH - 8.0);
    CGFloat minCX = 4.0 + pillW * 0.5;
    CGFloat maxCX = capW - 4.0 - pillW * 0.5;
    CGPoint loc = [pan locationInView:self.glassView.contentView];
    CGFloat clampedCX = MAX(minCX, MIN(maxCX, loc.x));
    CGFloat capMidY = capH * 0.5;

    if (pan.state == UIGestureRecognizerStateBegan) {
        self.isDraggingPill = YES;
        if (self.pillAnimator) {
            [self.pillAnimator stopAnimation:YES];
            self.pillAnimator = nil;
        }
        self.dragHoverIndex = KyoTokNearestSelectableTabIndex(buttons, clampedCX, capW);
        self.pillView.hidden = NO;

        CGFloat omega = (CGFloat)(2.0 * M_PI) / 0.22;
        UISpringTimingParameters *spring =
            [[UISpringTimingParameters alloc] initWithMass:1.0
                                                 stiffness:omega * omega
                                                   damping:2.0 * 0.80 * omega
                                           initialVelocity:CGVectorMake(0.0, 0.0)];
        UIViewPropertyAnimator *lift =
            [[UIViewPropertyAnimator alloc] initWithDuration:0.0 timingParameters:spring];
        [lift addAnimations:^{
            self.pillView.bounds = CGRectMake(0.0, 0.0, pillW, pillH);
            self.pillView.center = CGPointMake(clampedCX, capMidY);
            self.pillView.transform = CGAffineTransformMakeScale(1.06, 1.08);
            self.glassView.transform = CGAffineTransformMakeScale(1.015, 1.02);
            self.shadowHost.transform = CGAffineTransformMakeScale(1.015, 1.02);
        }];
        self.pillAnimator = lift;
        [lift startAnimation];
    } else if (pan.state == UIGestureRecognizerStateChanged) {
        if (self.pillAnimator) {
            [self.pillAnimator stopAnimation:YES];
            self.pillAnimator = nil;
        }
        self.pillView.center = CGPointMake(clampedCX, capMidY);
        NSInteger hover = KyoTokNearestSelectableTabIndex(buttons, clampedCX, capW);
        if (hover >= 0 && hover != self.dragHoverIndex) {
            self.dragHoverIndex = hover;
        }
    } else if (pan.state == UIGestureRecognizerStateEnded ||
               pan.state == UIGestureRecognizerStateCancelled ||
               pan.state == UIGestureRecognizerStateFailed) {
        CGPoint vel = [pan velocityInView:self.glassView.contentView];
        CGFloat projectedCX = MAX(minCX, MIN(maxCX, loc.x + vel.x * 0.085));
        NSInteger targetIdx = (pan.state == UIGestureRecognizerStateEnded)
            ? KyoTokNearestSelectableTabIndex(buttons, projectedCX, capW)
            : self.lastSelectedIndex;
        if (targetIdx < 0 || targetIdx >= (NSInteger)buttons.count) {
            targetIdx = MAX(0, MIN((NSInteger)buttons.count - 1, self.lastSelectedIndex));
        }
        UIView *targetBtn = buttons[(NSUInteger)targetIdx];
        NSInteger prevIdx = self.lastSelectedIndex;
        self.isDraggingPill = NO;
        self.dragHoverIndex = -1;
        self.pendingSelectedButton = targetBtn;
        self.lastSelectedIndex = targetIdx;
        self.hasPlacedPill = YES;

        CGFloat targetCX = ((CGFloat)targetIdx + 0.5) * slotW;
        if (self.pillAnimator) {
            [self.pillAnimator stopAnimation:YES];
            self.pillAnimator = nil;
        }
        CGFloat omega = (CGFloat)(2.0 * M_PI) / 0.28;
        UISpringTimingParameters *spring =
            [[UISpringTimingParameters alloc] initWithMass:1.0
                                                 stiffness:omega * omega
                                                   damping:2.0 * 0.80 * omega
                                           initialVelocity:CGVectorMake(0.0, 0.0)];
        UIViewPropertyAnimator *settle =
            [[UIViewPropertyAnimator alloc] initWithDuration:0.0 timingParameters:spring];
        [settle addAnimations:^{
            self.pillView.transform = CGAffineTransformIdentity;
            self.pillView.bounds = CGRectMake(0.0, 0.0, pillW, pillH);
            self.pillView.center = CGPointMake(targetCX, capMidY);
            self.glassView.transform = CGAffineTransformIdentity;
            self.shadowHost.transform = CGAffineTransformIdentity;
        }];
        __weak typeof(self) weakSelf = self;
        [settle addCompletion:^(UIViewAnimatingPosition finalPosition) {
            if (weakSelf.pillAnimator == settle) {
                weakSelf.pillAnimator = nil;
            }
        }];
        self.pillAnimator = settle;
        [settle startAnimation];

        if (pan.state == UIGestureRecognizerStateEnded && targetIdx != prevIdx &&
            [targetBtn isKindOfClass:[UIControl class]]) {
            [(UIControl *)targetBtn sendActionsForControlEvents:UIControlEventTouchUpInside];
            __weak TTKTabBar *weakTB = tb;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                TTKTabBar *strongTB = weakTB;
                if (!strongTB) return;
                KyoTokTabBarGlassState *st = objc_getAssociatedObject(strongTB, KyoTokTabBarGlassStateKey);
                if (st && !st.isDraggingPill) {
                    st.pendingSelectedButton = nil;
                    KyoTokApplyTabBarGlass(strongTB, YES);
                }
            });
        }
    }
}

@end

static BOOL KyoTokTabBarGlassRuntimeAvailable(void) {
    Class glassClass = NSClassFromString(@"UIGlassEffect");
    return glassClass != Nil && [glassClass respondsToSelector:@selector(effectWithStyle:)];
}

static BOOL KyoTokTabBarGlassAllowed(void) {
    return KyoTokTabBarGlassRuntimeAvailable() &&
           [KyoTokSettings boolForKey:@"liquid_glass_tabbar"] &&
           ![KyoTokSettings boolForKey:@"tabbar_matte_blur"];
}

// Detected directly from TikTok 48.2.0's live TTKTabBarAnimationContentView hierarchy:
// unselected icon image sits at index 0 (alpha=1->0) and selected icon at index 1 (alpha=0->1).
static BOOL KyoTokTabButtonAppearsSelected(UIView *btn) {
    if (!btn) return NO;
    NSString *clsName = NSStringFromClass([btn class]);
    if ([clsName isEqualToString:@"AWETabBarPlusButton"]) return NO;
    if ([btn respondsToSelector:@selector(isSelected)] && [(UIControl *)btn isSelected]) {
        return YES;
    }
    for (UIView *child in btn.subviews) {
        NSString *childCls = NSStringFromClass([child class]);
        if (![childCls containsString:@"AnimationContentView"] &&
            ![childCls containsString:@"ContentView"]) {
            continue;
        }
        NSMutableArray<UIImageView *> *iconViews = [NSMutableArray array];
        for (UIView *leaf in child.subviews) {
            if ([leaf isKindOfClass:[UIImageView class]] && !leaf.hidden &&
                CGRectGetWidth(leaf.frame) >= 20.0 && CGRectGetHeight(leaf.frame) >= 20.0) {
                [iconViews addObject:(UIImageView *)leaf];
            }
        }
        if (iconViews.count >= 2) {
            if (iconViews[1].alpha > 0.5 && iconViews[0].alpha < 0.5) {
                return YES;
            }
        }
    }
    return NO;
}

static UIColor *KyoTokTabGlassTintColorForID(NSString *tintID) {
    if (!tintID.length || [tintID isEqualToString:@"none"]) return nil;
    for (KyoTokAccentOption *opt in [KyoTokSettings allAccents]) {
        if ([opt.identifier isEqualToString:tintID]) {
            return [UIColor colorWithRed:opt.red green:opt.green blue:opt.blue alpha:1.0];
        }
    }
    return nil;
}

static UIVisualEffect *KyoTokMakeTabBarGlassEffect(NSString *styleName,
                                                   UIColor *tintColor,
                                                   double tintAlpha,
                                                   BOOL *outUsedNativeTint) {
    if (outUsedNativeTint) *outUsedNativeTint = NO;
    Class glassClass = NSClassFromString(@"UIGlassEffect");
    if (!glassClass || ![glassClass respondsToSelector:@selector(effectWithStyle:)]) return nil;
    NSInteger styleCode = [styleName isEqualToString:@"clear"] ? 1 : 0;
    UIVisualEffect *effect = [(Class<KyoTokTabGlassEffectFactory>)glassClass effectWithStyle:styleCode];
    if (!effect && styleCode == 1) {
        effect = [(Class<KyoTokTabGlassEffectFactory>)glassClass effectWithStyle:0];
    }
    if (!effect) return nil;
    if ([effect respondsToSelector:@selector(setInteractive:)]) {
        [(id<KyoTokTabGlassEffectConfigurable>)effect setInteractive:YES];
    }
    if (tintColor && tintAlpha > 0.005 && [effect respondsToSelector:@selector(setTintColor:)]) {
        [(id<KyoTokTabGlassEffectConfigurable>)effect setTintColor:[tintColor colorWithAlphaComponent:tintAlpha]];
        if (outUsedNativeTint) *outUsedNativeTint = YES;
    }
    return effect;
}

static KyoTokTabBarGlassState *KyoTokGetTabBarGlassState(TTKTabBar *tabBar, BOOL create) {
    if (!tabBar) return nil;
    KyoTokTabBarGlassState *state = objc_getAssociatedObject(tabBar, KyoTokTabBarGlassStateKey);
    if (!state && create) {
        state = [KyoTokTabBarGlassState new];
        objc_setAssociatedObject(tabBar, KyoTokTabBarGlassStateKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return state;
}

static BOOL KyoTokViewIsTabButton(UIView *view) {
    if (!view) return NO;
    NSString *clsName = NSStringFromClass([view class]);
    return [clsName isEqualToString:@"TTKTabBarButton"] ||
           [clsName isEqualToString:@"AWETabBarPlusButton"] ||
           [clsName hasSuffix:@"TabBarButton"];
}

static void KyoTokRestoreTabBarNativeChrome(TTKTabBar *tabBar, KyoTokTabBarGlassState *state) {
    if (!state) return;
    if (state.pillAnimator) {
        [state.pillAnimator stopAnimation:YES];
        state.pillAnimator = nil;
    }
    state.isDraggingPill = NO;
    state.shadowHost.transform = CGAffineTransformIdentity;
    state.glassView.transform = CGAffineTransformIdentity;
    state.pillView.transform = CGAffineTransformIdentity;
    state.shadowHost.hidden = YES;
    state.glassView.hidden = YES;
    if (state.pillPanGesture) {
        state.pillPanGesture.enabled = NO;
    }
    if (state.didModifyChrome) {
        for (UIView *bg in [state.hiddenChromeViews allObjects]) {
            bg.hidden = NO;
            if (bg.alpha < 0.05) {
                bg.alpha = 1.0;
            }
        }
        [state.hiddenChromeViews removeAllObjects];
        for (UIView *btn in [[state.savedButtonFrames keyEnumerator] allObjects]) {
            NSValue *origFrame = [state.savedButtonFrames objectForKey:btn];
            if (origFrame) {
                btn.frame = origFrame.CGRectValue;
            }
        }
        [state.savedButtonFrames removeAllObjects];
        state.pendingSelectedButton = nil;
        KyoTokUpdatingTabBarGlassBg = YES;
        tabBar.backgroundColor = state.savedBackgroundColor ?: [UIColor clearColor];
        KyoTokUpdatingTabBarGlassBg = NO;
        tabBar.clipsToBounds = state.savedClipsToBounds;
        state.didModifyChrome = NO;
    }
}

static void KyoTokApplyTabBarGlass(TTKTabBar *tabBar, BOOL animated) {
    if (!tabBar || CGRectGetWidth(tabBar.bounds) < 120.0) return;
    BOOL allowed = KyoTokTabBarGlassAllowed();
    KyoTokTabBarGlassState *state = KyoTokGetTabBarGlassState(tabBar, allowed);
    if (!allowed) {
        KyoTokRestoreTabBarNativeChrome(tabBar, state);
        return;
    }

    NSString *styleName = [KyoTokSettings tabGlassStyle];
    NSString *themeName = [KyoTokSettings tabGlassTheme];
    NSString *tintID = [KyoTokSettings tabGlassTintID];
    double tintAlpha = [KyoTokSettings tabGlassTintAlpha];
    double radiusSetting = [KyoTokSettings tabGlassRadius];
    BOOL shadowOn = [KyoTokSettings tabGlassShadowEnabled];
    BOOL pillOn = [KyoTokSettings tabGlassPillEnabled];
    double pillAlpha = [KyoTokSettings tabGlassPillAlpha];
    BOOL autoFit = [KyoTokSettings tabGlassAutoFit];

    // Collect visible tab buttons and suppress TikTok's flat opaque bar chrome behind the capsule.
    NSMutableArray<UIView *> *buttons = [NSMutableArray array];
    NSInteger selectedIndex = -1;
    UIView *selectedButton = nil;
    CGFloat barW = CGRectGetWidth(tabBar.bounds);
    for (UIView *sub in tabBar.subviews) {
        if (sub == state.shadowHost || sub == state.glassView) continue;
        if (KyoTokViewIsTabButton(sub)) {
            if (!sub.hidden && sub.alpha > 0.01 && CGRectGetWidth(sub.frame) > 10.0) {
                [buttons addObject:sub];
                if (KyoTokTabButtonAppearsSelected(sub)) {
                    selectedButton = sub;
                }
            }
            continue;
        }
        NSString *clsName = NSStringFromClass([sub class]);
        BOOL isBg = [clsName containsString:@"TabBarBackground"] ||
                    [clsName containsString:@"BackgroundView"] ||
                    [clsName containsString:@"Snapshot"] ||
                    [sub isKindOfClass:[UIVisualEffectView class]];
        BOOL isThinDivider = (CGRectGetHeight(sub.frame) <= 1.5 && CGRectGetWidth(sub.frame) > barW * 0.5);
        if (isBg || isThinDivider) {
            [state.hiddenChromeViews addObject:sub];
            sub.hidden = YES;
        }
    }

    [buttons sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
        CGFloat ax = CGRectGetMinX(a.frame);
        CGFloat bx = CGRectGetMinX(b.frame);
        if (ax < bx) return NSOrderedAscending;
        if (ax > bx) return NSOrderedDescending;
        return NSOrderedSame;
    }];
    state.notedButtonCount = buttons.count;
    state.hasNativeSlots = (buttons.count > 0);

    // Prefer TikTok's real selected icon alpha state; fall back to instant tap target or last index.
    if (selectedButton) {
        selectedIndex = (NSInteger)[buttons indexOfObject:selectedButton];
        if (state.pendingSelectedButton == selectedButton) {
            state.pendingSelectedButton = nil;
        }
    } else if (state.pendingSelectedButton && [buttons containsObject:state.pendingSelectedButton]) {
        selectedButton = state.pendingSelectedButton;
        selectedIndex = (NSInteger)[buttons indexOfObject:selectedButton];
    } else if (state.lastSelectedIndex >= 0 && state.lastSelectedIndex < (NSInteger)buttons.count) {
        selectedButton = buttons[(NSUInteger)state.lastSelectedIndex];
        selectedIndex = state.lastSelectedIndex;
    } else {
        for (NSUInteger i = 0; i < buttons.count; i++) {
            NSString *clsName = NSStringFromClass([buttons[i] class]);
            if (![clsName isEqualToString:@"AWETabBarPlusButton"]) {
                selectedButton = buttons[i];
                selectedIndex = (NSInteger)i;
                break;
            }
        }
    }

    if (!state.didModifyChrome) {
        state.savedBackgroundColor = tabBar.backgroundColor;
        state.savedClipsToBounds = tabBar.clipsToBounds;
        state.didModifyChrome = YES;
    }
    KyoTokUpdatingTabBarGlassBg = YES;
    tabBar.backgroundColor = [UIColor clearColor];
    KyoTokUpdatingTabBarGlassBg = NO;
    tabBar.clipsToBounds = NO;

    // Save original frames before distributing buttons evenly inside the floating capsule.
    for (UIView *btn in buttons) {
        if (![state.savedButtonFrames objectForKey:btn]) {
            [state.savedButtonFrames setObject:[NSValue valueWithCGRect:btn.frame] forKey:btn];
        }
    }

    // Compute capsule frame from original bar-span metrics so repeat layouts never shrink inward!
    CGRect origUnion = CGRectNull;
    for (UIView *btn in buttons) {
        NSValue *origVal = [state.savedButtonFrames objectForKey:btn];
        CGRect bf = origVal ? origVal.CGRectValue : btn.frame;
        origUnion = CGRectIsNull(origUnion) ? bf : CGRectUnion(origUnion, bf);
    }
    CGFloat barH = CGRectGetHeight(tabBar.bounds);
    CGFloat capsuleH = 56.0;
    CGFloat capsuleY = (barH >= 64.0) ? 6.0 : floor((barH - capsuleH) * 0.5);
    CGFloat capX = autoFit ? MAX(12.0, floor(CGRectGetMinX(origUnion) + 12.0)) : 6.0;
    CGFloat capR = autoFit ? MIN(barW - 12.0, ceil(CGRectGetMaxX(origUnion) - 12.0)) : (barW - 6.0);
    CGRect capsuleFrame = CGRectMake(capX, capsuleY, MAX(120.0, capR - capX), capsuleH);
    if (CGRectIsEmpty(capsuleFrame)) return;

    // Keep each button at its native 78x49 width (internal icon/label frames assume 78pt center),
    // center horizontally on its capsule slot, and center optically inside the 56pt capsule.
    if (buttons.count > 0) {
        CGFloat slotW = capsuleFrame.size.width / (CGFloat)buttons.count;
        CGFloat capMidY = capsuleFrame.origin.y + capsuleFrame.size.height * 0.5;
        for (NSUInteger i = 0; i < buttons.count; i++) {
            UIView *btn = buttons[i];
            NSValue *origVal = [state.savedButtonFrames objectForKey:btn];
            CGSize origSize = origVal ? origVal.CGRectValue.size : btn.frame.size;
            BOOL isPlus = [NSStringFromClass([btn class]) isEqualToString:@"AWETabBarPlusButton"];
            CGFloat slotCenterX = capsuleFrame.origin.x + ((CGFloat)i + 0.5) * slotW;
            CGFloat targetX = slotCenterX - origSize.width * 0.5;
            // Regular TTKTabBarButton visible content spans y=12.5..49 (optical center=30.75);
            // AWETabBarPlusButton icon spans y=4.3..44.3 (centered in 49pt).
            CGFloat targetY = isPlus
                ? floor(capMidY - origSize.height * 0.5)
                : floor(capMidY - 30.75);
            CGRect next = CGRectMake(targetX, targetY, origSize.width, origSize.height);
            if (fabs(btn.frame.origin.x - next.origin.x) > 0.5 ||
                fabs(btn.frame.origin.y - next.origin.y) > 0.5 ||
                fabs(btn.frame.size.width - next.size.width) > 0.5) {
                btn.frame = next;
            }
        }
    }

    state.tabBar = tabBar;
    if (!state.pillPanGesture) {
        UIPanGestureRecognizer *pan =
            [[UIPanGestureRecognizer alloc] initWithTarget:state action:@selector(handlePillPan:)];
        pan.minimumNumberOfTouches = 1;
        pan.maximumNumberOfTouches = 1;
        pan.cancelsTouchesInView = YES;
        pan.delaysTouchesBegan = NO;
        pan.delegate = state;
        state.pillPanGesture = pan;
        [tabBar addGestureRecognizer:pan];
    }
    state.pillPanGesture.enabled = YES;

    if (!state.shadowHost) {
        UIView *shadowHost = [[UIView alloc] initWithFrame:CGRectZero];
        shadowHost.backgroundColor = [UIColor clearColor];
        shadowHost.userInteractionEnabled = NO;
        shadowHost.layer.shadowColor = [UIColor blackColor].CGColor;
        shadowHost.layer.shadowOpacity = 0.30;
        shadowHost.layer.shadowRadius = 14.0;
        shadowHost.layer.shadowOffset = CGSizeMake(0.0, 5.0);
        state.shadowHost = shadowHost;
        [tabBar insertSubview:shadowHost atIndex:0];
    }

    UIColor *tintColor = KyoTokTabGlassTintColorForID(tintID);
    NSString *effectKey = [NSString stringWithFormat:@"%@|%@|%d",
                           styleName, tintID ?: @"none", (int)llround(tintAlpha * 50.0)];
    BOOL usedNativeTint = NO;

    if (!state.glassView) {
        UIVisualEffect *effect = KyoTokMakeTabBarGlassEffect(styleName, tintColor, tintAlpha, &usedNativeTint);
        if (!effect) return;
        UIVisualEffectView *gv = [[UIVisualEffectView alloc] initWithEffect:effect];
        gv.userInteractionEnabled = NO;
        gv.layer.cornerCurve = kCACornerCurveContinuous;
        gv.clipsToBounds = YES;
        state.glassView = gv;
        state.appliedEffectKey = effectKey;

        UIView *tintView = [[UIView alloc] initWithFrame:gv.contentView.bounds];
        tintView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        tintView.userInteractionEnabled = NO;
        state.tintView = tintView;
        [gv.contentView addSubview:tintView];

        UIView *pillView = [[UIView alloc] initWithFrame:CGRectZero];
        pillView.userInteractionEnabled = NO;
        pillView.layer.cornerCurve = kCACornerCurveContinuous;
        pillView.layer.borderWidth = 0.5;
        state.pillView = pillView;
        [gv.contentView addSubview:pillView];

        [tabBar insertSubview:gv aboveSubview:state.shadowHost];
    } else if (![state.appliedEffectKey isEqualToString:effectKey]) {
        UIVisualEffect *effect = KyoTokMakeTabBarGlassEffect(styleName, tintColor, tintAlpha, &usedNativeTint);
        if (effect) {
            state.glassView.effect = effect;
            state.appliedEffectKey = effectKey;
        }
    } else {
        usedNativeTint = YES;
    }

    // Keep shadowHost strictly behind glassView, and glassView strictly behind TikTok's buttons.
    if (tabBar.subviews.firstObject != state.shadowHost) {
        [tabBar insertSubview:state.shadowHost atIndex:0];
    }
    if (tabBar.subviews.count > 1 && tabBar.subviews[1] != state.glassView) {
        [tabBar insertSubview:state.glassView aboveSubview:state.shadowHost];
    }

    CGRect prevCapsuleFrame = state.lastCapsuleFrame;
    state.lastCapsuleFrame = capsuleFrame;

    CGFloat radius = (radiusSetting > 0.5)
        ? MIN(radiusSetting, capsuleFrame.size.height * 0.5)
        : (capsuleFrame.size.height * 0.5);

    state.shadowHost.hidden = !shadowOn;
    if (!state.isDraggingPill && CGAffineTransformIsIdentity(state.shadowHost.transform)) {
        state.shadowHost.frame = capsuleFrame;
        if (shadowOn) {
            state.shadowHost.layer.shadowPath =
                [UIBezierPath bezierPathWithRoundedRect:state.shadowHost.bounds cornerRadius:radius].CGPath;
        }
    }

    state.glassView.hidden = NO;
    if (!state.isDraggingPill && CGAffineTransformIsIdentity(state.glassView.transform)) {
        state.glassView.frame = capsuleFrame;
    }
    state.glassView.layer.cornerRadius = radius;
    UIUserInterfaceStyle uiStyle = UIUserInterfaceStyleUnspecified;
    if ([themeName isEqualToString:@"dark"]) uiStyle = UIUserInterfaceStyleDark;
    else if ([themeName isEqualToString:@"light"]) uiStyle = UIUserInterfaceStyleLight;
    state.glassView.overrideUserInterfaceStyle = uiStyle;
    // Rely on UIGlassEffect's own optical specular rim edge with no manual flat border.
    state.glassView.layer.borderWidth = 0.0;
    BOOL lightMode = (uiStyle == UIUserInterfaceStyleLight);

    if (!usedNativeTint && tintColor && tintAlpha > 0.005) {
        state.tintView.hidden = NO;
        state.tintView.backgroundColor = [tintColor colorWithAlphaComponent:tintAlpha];
    } else {
        state.tintView.hidden = YES;
    }

    state.pillView.hidden = !(pillOn && selectedButton != nil && selectedIndex >= 0);
    if (pillOn && selectedButton && selectedIndex >= 0 && !state.isDraggingPill) {
        // Compute exact concentric slot rect inside the glass capsule (zero drift, exact nested radii).
        CGFloat slotW = capsuleFrame.size.width / (CGFloat)MAX(buttons.count, 1);
        CGFloat pillW = MAX(32.0, slotW - 8.0);
        CGFloat pillH = MAX(32.0, capsuleFrame.size.height - 8.0);
        CGFloat targetCX = ((CGFloat)selectedIndex + 0.5) * slotW;
        CGFloat capMidY = capsuleFrame.size.height * 0.5;
        CGFloat pillRadius = MAX(8.0, radius - 4.0);
        UIColor *pillFill = lightMode
            ? [UIColor colorWithWhite:0.0 alpha:MIN(0.32, pillAlpha * 0.58)]
            : [UIColor colorWithWhite:1.0 alpha:pillAlpha];
        UIColor *pillBorder = lightMode
            ? [UIColor colorWithWhite:1.0 alpha:0.28]
            : [UIColor colorWithWhite:1.0 alpha:0.14];

        BOOL selectionChanged = (state.lastSelectedIndex != selectedIndex);
        BOOL sameCapsuleSize = (fabs(prevCapsuleFrame.size.width - capsuleFrame.size.width) < 1.0);
        // Always spring-animate whenever selected tab changes — even if triggered from layoutSubviews!
        BOOL shouldAnimate = state.hasPlacedPill && selectionChanged && sameCapsuleSize &&
                             !UIAccessibilityIsReduceMotionEnabled();
        state.lastSelectedIndex = selectedIndex;
        state.hasPlacedPill = YES;

        void (^updatePill)(void) = ^{
            state.pillView.bounds = CGRectMake(0.0, 0.0, pillW, pillH);
            state.pillView.center = CGPointMake(targetCX, capMidY);
            state.pillView.layer.cornerRadius = pillRadius;
            state.pillView.backgroundColor = pillFill;
            state.pillView.layer.borderColor = pillBorder.CGColor;
        };
        if (shouldAnimate) {
            if (state.pillAnimator) {
                [state.pillAnimator stopAnimation:YES];
                state.pillAnimator = nil;
            }
            CGFloat omega = (CGFloat)(2.0 * M_PI) / 0.30;
            UISpringTimingParameters *spring =
                [[UISpringTimingParameters alloc] initWithMass:1.0
                                                     stiffness:omega * omega
                                                       damping:2.0 * 0.80 * omega
                                               initialVelocity:CGVectorMake(0.0, 0.0)];
            UIViewPropertyAnimator *anim =
                [[UIViewPropertyAnimator alloc] initWithDuration:0.0 timingParameters:spring];
            [anim addAnimations:updatePill];
            __weak KyoTokTabBarGlassState *weakState = state;
            [anim addCompletion:^(UIViewAnimatingPosition finalPosition) {
                if (weakState.pillAnimator == anim) {
                    weakState.pillAnimator = nil;
                }
            }];
            state.pillAnimator = anim;
            [anim startAnimation];
        } else {
            state.pillView.transform = CGAffineTransformIdentity;
            updatePill();
        }
    }
}

void KyoTokApplyTabBarGlassToAll(BOOL animated) {
    for (TTKTabBar *tabBar in [KyoTokActiveTabBars() allObjects]) {
        KyoTokApplyTabBarGlass(tabBar, animated);
    }
}


%group TabBarHooks

%hook TTKTabBar

- (void)layoutSubviews {
    %orig;
    [KyoTokActiveTabBars() addObject:self];
    if ([KyoTokSettings boolForKey:@"oled_dim"] && !KyoTokHasDimmedAncestor(self) && self.alpha > KyoTokOLEDBarAlpha) {
        self.alpha = KyoTokOLEDBarAlpha;
    }
    KyoTokApplyTabBarGlass(self, NO);
}

- (void)setBackgroundColor:(UIColor *)color {
    if (!KyoTokUpdatingTabBarGlassBg && KyoTokTabBarGlassAllowed()) {
        %orig([UIColor clearColor]);
        return;
    }
    %orig(color);
}

- (BOOL)isLiquidGlassTabBarChromeEnabled {
    BOOL glassOn = [KyoTokSettings boolForKey:@"liquid_glass_tabbar"];
    BOOL matteOn = [KyoTokSettings boolForKey:@"tabbar_matte_blur"];
    if (glassOn || matteOn) {
        static BOOL logged = NO;
        if (!logged) {
            logged = YES;
            os_log(OS_LOG_DEFAULT, "KyoTok native LiquidGlass chrome gate = YES (glass=%d matte=%d orig=%d)",
                   glassOn, matteOn, %orig);
        }
        return YES;
    }
    return %orig;
}

- (BOOL)supportsLiquidGlassFullBarBackground {
    if ([KyoTokSettings boolForKey:@"tabbar_matte_blur"]) return YES;
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return NO;
    return %orig;
}

- (BOOL)liquidGlassFullBarBackgroundEnabled {
    if ([KyoTokSettings boolForKey:@"tabbar_matte_blur"]) return YES;
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return NO;
    return %orig;
}

- (BOOL)usesFixedDarkVerticalChrome {
    if ([KyoTokSettings boolForKey:@"tabbar_matte_blur"] ||
        [KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) {
        return NO;
    }
    return %orig;
}

- (void)setAlpha:(CGFloat)alpha {
    if (!KyoTokSettingOLEDAlpha && [KyoTokSettings boolForKey:@"oled_dim"] &&
        !KyoTokHasDimmedAncestor(self) && alpha > KyoTokOLEDBarAlpha) {
        %orig(KyoTokOLEDBarAlpha);
        return;
    }
    %orig(alpha);
}

%end

%hook TTKTabBarController

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    [KyoTokActiveTabBarControllers() addObject:self];
    KyoTokApplyOLEDToTabBarController(self, [KyoTokSettings boolForKey:@"oled_dim"]);
}

- (void)viewDidLayoutSubviews {
    %orig;
    [KyoTokActiveTabBarControllers() addObject:self];
    if ([KyoTokSettings boolForKey:@"oled_dim"]) {
        KyoTokApplyOLEDToTabBarController(self, YES);
    }
    KyoTokApplyTabBarGlassToAll(NO);
}

- (void)tabBarDidLayoutButtons {
    %orig;
    [KyoTokActiveTabBarControllers() addObject:self];
    if ([KyoTokSettings boolForKey:@"oled_dim"]) {
        KyoTokApplyOLEDToTabBarController(self, YES);
    }
    KyoTokApplyTabBarGlassToAll(NO);
}

- (void)updateSelectedButtonType:(NSInteger)type {
    %orig(type);
    KyoTokTriggerTabHapticIfEnabled();
    KyoTokApplyTabBarGlassToAll(YES);
    dispatch_async(dispatch_get_main_queue(), ^{
        KyoTokApplyTabBarGlassToAll(YES);
    });
}

- (void)refreshTabbarThemeForSelectedButton {
    %orig;
    [KyoTokActiveTabBarControllers() addObject:self];
    if ([KyoTokSettings boolForKey:@"oled_dim"]) {
        KyoTokApplyOLEDToTabBarController(self, YES);
    }
    KyoTokApplyTabBarGlassToAll(YES);
}

- (void)presentViewController:(UIViewController *)vcToPresent
                     animated:(BOOL)flag
                   completion:(void (^)(void))completion {
    if (vcToPresent) {
        os_log(OS_LOG_DEFAULT, "KyoTok tabbar present vc=%{public}@",
               NSStringFromClass([vcToPresent class]));
    }
    __weak UIViewController *weakSelf = (UIViewController *)self;
    __weak UIViewController *weakPresented = vcToPresent;
    void (^wrapped)(void) = ^{
        if (completion) completion();
        UIViewController *s = weakSelf;
        UIViewController *p = weakPresented;
        if (s && p) {
            UIWindow *win = s.view.window ?: p.view.window;
            KyoTokInspectPotentialDrawerVC(p, win);
            KyoTokScanWindowForSideDrawer(win);
        }
    };
    %orig(vcToPresent, flag, wrapped);
    for (NSNumber *delay in @[ @0.10, @0.30, @0.65 ]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            UIViewController *s = weakSelf;
            UIViewController *p = weakPresented;
            UIWindow *win = s.view.window ?: p.view.window;
            if (p && win) KyoTokInspectPotentialDrawerVC(p, win);
            if (win) KyoTokScanWindowForSideDrawer(win);
        });
    }
}

%end

%hook TTKTabBarButton

- (void)setSelected:(BOOL)selected {
    %orig(selected);
    if (selected) {
        UIView *sup = self.superview;
        if (sup && [NSStringFromClass([sup class]) isEqualToString:@"TTKTabBar"]) {
            KyoTokTabBarGlassState *state = KyoTokGetTabBarGlassState((TTKTabBar *)sup, NO);
            if (state) state.pendingSelectedButton = self;
            KyoTokApplyTabBarGlass((TTKTabBar *)sup, YES);
        }
    }
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    %orig(touches, event);
    UITouch *touch = touches.anyObject;
    if (!touch) return;
    CGPoint pt = [touch locationInView:self];
    if (!CGRectContainsPoint(CGRectInset(self.bounds, -6.0, -6.0), pt)) return;
    UIView *sup = self.superview;
    if (sup && [NSStringFromClass([sup class]) isEqualToString:@"TTKTabBar"]) {
        TTKTabBar *tb = (TTKTabBar *)sup;
        KyoTokTabBarGlassState *state = KyoTokGetTabBarGlassState(tb, NO);
        if (state) state.pendingSelectedButton = self;
        KyoTokApplyTabBarGlass(tb, YES);
        __weak TTKTabBar *weakTB = tb;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.18 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            TTKTabBar *strongTB = weakTB;
            if (!strongTB) return;
            KyoTokTabBarGlassState *st = KyoTokGetTabBarGlassState(strongTB, NO);
            if (st) st.pendingSelectedButton = nil;
            KyoTokApplyTabBarGlass(strongTB, YES);
        });
    }
}

%end

%end

void KyoTokInitTabBarHooks(void) {
    %init(TabBarHooks);
}
