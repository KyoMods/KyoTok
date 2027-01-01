%config(generator=internal);
#import "KyoTokHooksPrivate.h"
#import "KyoTokPrivacyLock.h"

#pragma mark - Native UIGlassEffect floating tab bar capsule (iOS 26+)

@protocol KyoTokTabGlassEffectFactory <NSObject>
+ (UIVisualEffect *)effectWithStyle:(NSInteger)style;
@end

@protocol KyoTokTabGlassEffectConfigurable <NSObject>
@property (nonatomic, copy) UIColor *tintColor;
@property (nonatomic, getter=isInteractive) BOOL interactive;
@end

@protocol KyoTokTTKTabBarButtonDelegate <NSObject>
@optional
- (void)tabButtonDidClick:(id)button isBySlide:(BOOL)isBySlide;
@end

@protocol KyoTokTTKTabBarButtonInfo <NSObject>
@optional
- (NSInteger)currentStatus;
- (NSInteger)status;
- (NSInteger)type;
- (UIViewController *)viewController;
- (id<KyoTokTTKTabBarButtonDelegate>)actionDelegate;
- (void)onTapWithSender:(id)sender;
@end

@protocol KyoTokTTKTabBarControllerInfo <NSObject>
@optional
- (NSArray<UIView *> *)buttons;
- (UIView *)buttonForType:(NSInteger)type;
@end

static const void *KyoTokTabBarGlassStateKey = &KyoTokTabBarGlassStateKey;
static BOOL KyoTokUpdatingTabBarGlassBg = NO;

static inline Class KyoTokTTKTabBarClass(void) {
    static Class cls = Nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cls = objc_getClass("TTKTabBar");
    });
    return cls;
}

static inline Class KyoTokTTKTabBarControllerClass(void) {
    static Class cls = Nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cls = objc_getClass("TTKTabBarController");
    });
    return cls;
}

static inline Class KyoTokPlusButtonClass(void) {
    static Class cls = Nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cls = objc_getClass("AWETabBarPlusButton");
    });
    return cls;
}

static BOOL KyoTokIsPlusButton(UIView *view) {
    if (!view) return NO;
    Class plusCls = KyoTokPlusButtonClass();
    if (plusCls && [view isKindOfClass:plusCls]) return YES;
    return [NSStringFromClass([view class]) isEqualToString:@"AWETabBarPlusButton"];
}

static BOOL KyoTokRectsClose(CGRect a, CGRect b, CGFloat tol) {
    if (CGRectIsNull(a) || CGRectIsNull(b) || CGRectIsEmpty(a) || CGRectIsEmpty(b)) return NO;
    return fabs(a.origin.x - b.origin.x) <= tol &&
           fabs(a.origin.y - b.origin.y) <= tol &&
           fabs(a.size.width - b.size.width) <= tol &&
           fabs(a.size.height - b.size.height) <= tol;
}

static NSInteger KyoTokTabButtonStatus(UIView *btn) {
    if (!btn || KyoTokIsPlusButton(btn)) return 0;
    id<KyoTokTTKTabBarButtonInfo> info = (id<KyoTokTTKTabBarButtonInfo>)btn;
    if ([btn respondsToSelector:@selector(currentStatus)]) {
        return [info currentStatus];
    }
    if ([btn respondsToSelector:@selector(status)]) {
        return [info status];
    }
    return 0;
}

static BOOL KyoTokTabButtonIsSelectedByStatus(UIView *btn) {
    NSInteger st = KyoTokTabButtonStatus(btn);
    return (st & ~1L) == 2L;
}

static BOOL KyoTokTabButtonIsNormalByStatus(UIView *btn) {
    return KyoTokTabButtonStatus(btn) == 1L;
}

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
@property (nonatomic, weak) TTKTabBarController *controller;
@property (nonatomic, weak) UIView *hintedButton;
@property (nonatomic, assign) CFTimeInterval hintTimestamp;
@property (nonatomic, assign) CFTimeInterval hintTTL;
@property (nonatomic, assign) NSUInteger hintGeneration;
@property (nonatomic, assign) BOOL reconcileScheduled;
@property (nonatomic) CGRect pillTarget;
@property (nonatomic, strong) UIColor *savedBackgroundColor;
@property (nonatomic, assign) BOOL didModifyChrome;
@property (nonatomic, assign) BOOL savedClipsToBounds;
@property (nonatomic, assign) BOOL hasPlacedPill;
@property (nonatomic, assign) BOOL isDraggingPill;
@property (nonatomic, assign) NSInteger lastSelectedIndex;
@property (nonatomic, assign) CGRect lastCapsuleFrame;
@property (nonatomic, assign) CGFloat lastBarWidth;
- (void)handlePillPan:(UIPanGestureRecognizer *)pan;
@end

static BOOL KyoTokTabBarGlassAllowed(void);
static BOOL KyoTokViewIsTabButton(UIView *view);
static void KyoTokApplyTabBarGlass(TTKTabBar *tabBar, BOOL animated);
static KyoTokTabBarGlassState *KyoTokGetTabBarGlassState(TTKTabBar *tabBar, BOOL create);
static void KyoTokRecordButtonHint(TTKTabBar *tabBar, KyoTokTabBarGlassState *state, UIView *button, NSTimeInterval ttl);
static void KyoTokClearButtonHint(KyoTokTabBarGlassState *state);
static void KyoTokScheduleReconcile(TTKTabBar *tabBar, KyoTokTabBarGlassState *state, BOOL animated);
static BOOL KyoTokControllerOwnsBar(TTKTabBarController *controller, TTKTabBar *bar);
static NSArray<TTKTabBar *> *KyoTokAllBarsForController(TTKTabBarController *controller);

static NSArray<UIView *> *KyoTokSortedVisibleTabButtons(TTKTabBar *tabBar, KyoTokTabBarGlassState *state) {
    NSMutableArray<UIView *> *buttons = [NSMutableArray array];
    NSMutableArray<UIView *> *nativeOrder = [NSMutableArray array];
    if ([tabBar respondsToSelector:@selector(buttons)]) {
        NSArray<UIView *> *raw = [tabBar buttons];
        if ([raw isKindOfClass:[NSArray class]]) {
            for (id obj in raw) {
                if ([obj isKindOfClass:[UIView class]]) {
                    [nativeOrder addObject:(UIView *)obj];
                }
            }
        }
    }
    for (UIView *sub in tabBar.subviews) {
        if (sub == state.shadowHost || sub == state.glassView) continue;
        BOOL isButton = KyoTokViewIsTabButton(sub) || ([nativeOrder indexOfObjectIdenticalTo:sub] != NSNotFound);
        if (isButton && !sub.hidden && sub.alpha > 0.01 && CGRectGetWidth(sub.frame) > 10.0) {
            [buttons addObject:sub];
        }
    }
    [buttons sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
        CGFloat ax = CGRectGetMinX(a.frame);
        CGFloat bx = CGRectGetMinX(b.frame);
        if (fabs(ax - bx) > 0.5) {
            return (ax < bx) ? NSOrderedAscending : NSOrderedDescending;
        }
        NSUInteger ia = [nativeOrder indexOfObjectIdenticalTo:a];
        NSUInteger ib = [nativeOrder indexOfObjectIdenticalTo:b];
        if (ia != NSNotFound && ib != NSNotFound && ia != ib) {
            return (ia < ib) ? NSOrderedAscending : NSOrderedDescending;
        }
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
        if (KyoTokIsPlusButton(buttons[i])) continue;
        CGFloat center = ((CGFloat)i + 0.5) * slotW;
        CGFloat dist = fabs(center - targetCenterXInGlass);
        if (dist < bestDist) {
            bestDist = dist;
            bestIdx = (NSInteger)i;
        }
    }
    return bestIdx;
}

static void KyoTokTriggerTabButtonTap(UIView *targetBtn) {
    if (!targetBtn || KyoTokIsPlusButton(targetBtn)) return;
    id<KyoTokTTKTabBarButtonInfo> info = (id<KyoTokTTKTabBarButtonInfo>)targetBtn;
    if ([targetBtn respondsToSelector:@selector(actionDelegate)]) {
        id<KyoTokTTKTabBarButtonDelegate> delegate = [info actionDelegate];
        if (delegate && [delegate respondsToSelector:@selector(tabButtonDidClick:isBySlide:)]) {
            [delegate tabButtonDidClick:targetBtn isBySlide:YES];
            return;
        }
    }
    if ([targetBtn respondsToSelector:@selector(onTapWithSender:)]) {
        [info onTapWithSender:nil];
        return;
    }
    if ([targetBtn isKindOfClass:[UIControl class]]) {
        [(UIControl *)targetBtn sendActionsForControlEvents:UIControlEventTouchUpInside];
    }
}

@implementation KyoTokTabBarGlassState

- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    _hiddenChromeViews = [NSHashTable weakObjectsHashTable];
    _savedButtonFrames = [NSMapTable weakToStrongObjectsMapTable];
    _lastSelectedIndex = -1;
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
        // Reconcile against the accepted tab even if TikTok rejects the tap.
        self.pillTarget = CGRectNull;
        if (pan.state == UIGestureRecognizerStateEnded && targetIdx != prevIdx) {
            KyoTokRecordButtonHint(tb, self, targetBtn, 0.35);
            KyoTokTriggerTabButtonTap(targetBtn);
            KyoTokScheduleReconcile(tb, self, YES);
        } else if (pan.state != UIGestureRecognizerStateEnded) {
            KyoTokClearButtonHint(self);
        }
        KyoTokApplyTabBarGlass(tb, YES);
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

// Detected directly from TikTok 48.3.0's live TTKTabBarButton status and icon hierarchy.
// TTKTabBarButton uses currentStatus/status (1=normal, 2=selected, 3=repeat-selected),
// not UIControl.isSelected.
static BOOL KyoTokTabButtonAppearsSelected(UIView *btn) {
    if (!btn || KyoTokIsPlusButton(btn)) return NO;
    if (KyoTokTabButtonIsSelectedByStatus(btn)) {
        return YES;
    }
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

static void KyoTokClearButtonHint(KyoTokTabBarGlassState *state) {
    if (!state) return;
    state.hintedButton = nil;
    state.hintTimestamp = 0.0;
    state.hintTTL = 0.0;
    state.hintGeneration++;
}

static void KyoTokRecordButtonHint(TTKTabBar *tabBar, KyoTokTabBarGlassState *state, UIView *button, NSTimeInterval ttl) {
    if (!state) return;
    if (!button || KyoTokIsPlusButton(button)) {
        KyoTokClearButtonHint(state);
        return;
    }
    NSUInteger gen = ++state.hintGeneration;
    state.hintedButton = button;
    state.hintTimestamp = CACurrentMediaTime();
    state.hintTTL = ttl;
    if (ttl > 0.0 && tabBar) {
        __weak TTKTabBar *weakTB = tabBar;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((ttl + 0.04) * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            TTKTabBar *strongTB = weakTB;
            if (!strongTB) return;
            KyoTokTabBarGlassState *st = objc_getAssociatedObject(strongTB, KyoTokTabBarGlassStateKey);
            if (!st || st.hintGeneration != gen) return;
            st.hintedButton = nil;
            st.hintTimestamp = 0.0;
            st.hintTTL = 0.0;
            KyoTokApplyTabBarGlass(strongTB, YES);
        });
    }
}

static void KyoTokScheduleReconcile(TTKTabBar *tabBar, KyoTokTabBarGlassState *state, BOOL animated) {
    if (!tabBar || !state || state.reconcileScheduled) return;
    state.reconcileScheduled = YES;
    __weak TTKTabBar *weakTB = tabBar;
    dispatch_async(dispatch_get_main_queue(), ^{
        TTKTabBar *strongTB = weakTB;
        if (!strongTB) return;
        KyoTokTabBarGlassState *st = objc_getAssociatedObject(strongTB, KyoTokTabBarGlassStateKey);
        if (!st) return;
        st.reconcileScheduled = NO;
        KyoTokApplyTabBarGlass(strongTB, animated);
    });
}

static TTKTabBar *KyoTokMainTabBarForController(TTKTabBarController *controller) {
    if (!controller) return nil;
    Ivar ivar = class_getInstanceVariable([controller class], "mainTabBar");
    if (!ivar) return nil;
    const char *enc = ivar_getTypeEncoding(ivar);
    if (enc && enc[0] != '@' && enc[0] != '\0') return nil;
    id raw = object_getIvar(controller, ivar);
    Class barClass = KyoTokTTKTabBarClass();
    return (barClass && [raw isKindOfClass:barClass]) ? (TTKTabBar *)raw : nil;
}

static NSArray<TTKTabBar *> *KyoTokAllBarsForController(TTKTabBarController *controller) {
    if (!controller) return @[];
    Class barClass = KyoTokTTKTabBarClass();
    if (!barClass) return @[];
    NSMutableArray<TTKTabBar *> *result = [NSMutableArray array];
    id candidates[3] = {
        controller.tabBar,
        controller.visualTabBar,
        KyoTokMainTabBarForController(controller)
    };
    for (int i = 0; i < 3; i++) {
        id bar = candidates[i];
        if ([bar isKindOfClass:barClass] && [result indexOfObjectIdenticalTo:(TTKTabBar *)bar] == NSNotFound) {
            [result addObject:(TTKTabBar *)bar];
        }
    }
    return result;
}

static BOOL KyoTokControllerOwnsBar(TTKTabBarController *controller, TTKTabBar *bar) {
    if (!controller || !bar) return NO;
    return [KyoTokAllBarsForController(controller) indexOfObjectIdenticalTo:bar] != NSNotFound;
}

static TTKTabBarController *KyoTokTabControllerForBar(TTKTabBar *bar, KyoTokTabBarGlassState *state) {
    if (state.controller && KyoTokControllerOwnsBar(state.controller, bar)) {
        return state.controller;
    }
    Class cls = KyoTokTTKTabBarControllerClass();
    if (cls) {
        for (UIResponder *responder = bar.nextResponder; responder; responder = responder.nextResponder) {
            if ([responder isKindOfClass:cls]) {
                state.controller = (TTKTabBarController *)responder;
                return state.controller;
            }
        }
    }
    for (TTKTabBarController *candidate in KyoTokWeakAll(KyoTokActiveTabBarControllers())) {
        if (KyoTokControllerOwnsBar(candidate, bar)) {
            state.controller = candidate;
            return candidate;
        }
    }
    return nil;
}

static UIView *KyoTokTabButtonForSelectedType(TTKTabBarController *controller, NSArray<UIView *> *buttons) {
    if (!controller || buttons.count == 0) return nil;
    NSInteger type = controller.selectedButtonType;
    if ([controller respondsToSelector:@selector(buttonForType:)]) {
        id candidate = [(id<KyoTokTTKTabBarControllerInfo>)controller buttonForType:type];
        if ([candidate isKindOfClass:[UIView class]] && !KyoTokIsPlusButton((UIView *)candidate) &&
            [buttons indexOfObjectIdenticalTo:(UIView *)candidate] != NSNotFound) {
            return (UIView *)candidate;
        }
    }
    for (UIView *button in buttons) {
        if (KyoTokIsPlusButton(button) || ![button respondsToSelector:@selector(type)]) continue;
        if ([(id<KyoTokTTKTabBarButtonInfo>)button type] == type) return button;
    }
    return nil;
}

static UIView *KyoTokTabButtonForControllerSelection(TTKTabBarController *controller, NSArray<UIView *> *buttons) {
    if (!controller || buttons.count == 0) return nil;
    UITabBarController *tabs = (UITabBarController *)controller;
    UIViewController *selected = tabs.selectedViewController;
    if (selected) {
        for (UIView *button in buttons) {
            if (KyoTokIsPlusButton(button) || ![button respondsToSelector:@selector(viewController)]) continue;
            if ([(id<KyoTokTTKTabBarButtonInfo>)button viewController] == selected) return button;
        }
    }
    NSInteger index = controller.selectedIndex;
    NSUInteger maxCount = tabs.viewControllers.count;
    if ([controller respondsToSelector:@selector(buttons)]) {
        NSArray<UIView *> *ctrlButtons = [(id<KyoTokTTKTabBarControllerInfo>)controller buttons];
        if ([ctrlButtons isKindOfClass:[NSArray class]] && ctrlButtons.count > maxCount) {
            maxCount = ctrlButtons.count;
        }
    }
    if (index >= 0 && (NSUInteger)index < maxCount) {
        UIView *button = [controller buttonForIndex:index];
        if (button && !KyoTokIsPlusButton(button) && [buttons indexOfObjectIdenticalTo:button] != NSNotFound) {
            return button;
        }
    }
    return KyoTokTabButtonForSelectedType(controller, buttons);
}

static UIView *KyoTokSelectedTabButton(TTKTabBarController *controller,
                                       NSArray<UIView *> *buttons,
                                       KyoTokTabBarGlassState *state) {
    UIView *uniqueStatusBtn = nil;
    NSUInteger statusMatchCount = 0;
    for (UIView *button in buttons) {
        if (KyoTokTabButtonIsSelectedByStatus(button)) {
            statusMatchCount++;
            uniqueStatusBtn = button;
        }
    }

    if (state.hintedButton) {
        UIView *hint = state.hintedButton;
        BOOL fresh = (CACurrentMediaTime() - state.hintTimestamp) <= state.hintTTL;
        if (fresh && !KyoTokIsPlusButton(hint) && [buttons indexOfObjectIdenticalTo:hint] != NSNotFound) {
            BOOL superseded = (statusMatchCount == 1 &&
                               uniqueStatusBtn != hint &&
                               KyoTokTabButtonIsNormalByStatus(hint) &&
                               KyoTokTabButtonForSelectedType(controller, buttons) != hint);
            if (!superseded) {
                return hint;
            }
        }
        KyoTokClearButtonHint(state);
    }

    UIView *controllerBtn = KyoTokTabButtonForControllerSelection(controller, buttons);
    if (statusMatchCount == 1) {
        if (!controllerBtn || controllerBtn == uniqueStatusBtn || KyoTokTabButtonIsNormalByStatus(controllerBtn)) {
            return uniqueStatusBtn;
        }
        return controllerBtn;
    }
    if (statusMatchCount > 1 && controllerBtn && KyoTokTabButtonIsSelectedByStatus(controllerBtn)) {
        return controllerBtn;
    }
    if (controllerBtn) {
        return controllerBtn;
    }
    for (UIView *button in buttons) {
        if (KyoTokTabButtonAppearsSelected(button)) return button;
    }
    return nil;
}

static void KyoTokResetPillMotion(KyoTokTabBarGlassState *state) {
    [state.pillAnimator stopAnimation:YES];
    state.pillAnimator = nil;
    KyoTokClearButtonHint(state);
    state.isDraggingPill = NO;
    state.hasPlacedPill = NO;
    state.lastSelectedIndex = -1;
    state.pillTarget = CGRectNull;
    state.pillView.transform = CGAffineTransformIdentity;
    state.glassView.transform = CGAffineTransformIdentity;
    state.shadowHost.transform = CGAffineTransformIdentity;
}

static void KyoTokRestoreTabBarNativeChrome(TTKTabBar *tabBar, KyoTokTabBarGlassState *state) {
    if (!state) return;
    KyoTokResetPillMotion(state);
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

    if (tabBar.hidden || tabBar.alpha <= 0.05 || !tabBar.window) {
        KyoTokResetPillMotion(state);
        state.pillPanGesture.enabled = NO;
        return;
    }
    NSArray<UIView *> *buttons = KyoTokSortedVisibleTabButtons(tabBar, state);
    if (!buttons.count) {
        KyoTokResetPillMotion(state);
        state.pillPanGesture.enabled = NO;
        state.glassView.hidden = YES;
        state.shadowHost.hidden = YES;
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
    CGFloat barW = CGRectGetWidth(tabBar.bounds);
    for (UIView *sub in tabBar.subviews) {
        if (sub == state.shadowHost || sub == state.glassView) continue;
        if (KyoTokViewIsTabButton(sub)) continue;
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

    TTKTabBarController *controller = KyoTokTabControllerForBar(tabBar, state);
    UIView *selectedButton = KyoTokSelectedTabButton(controller, buttons, state);
    NSInteger selectedIndex = selectedButton ? (NSInteger)[buttons indexOfObjectIdenticalTo:selectedButton] : -1;

    if (!state.didModifyChrome) {
        state.savedBackgroundColor = tabBar.backgroundColor;
        state.savedClipsToBounds = tabBar.clipsToBounds;
        state.didModifyChrome = YES;
    }
    KyoTokUpdatingTabBarGlassBg = YES;
    tabBar.backgroundColor = [UIColor clearColor];
    KyoTokUpdatingTabBarGlassBg = NO;
    tabBar.clipsToBounds = NO;

    // Reset cached original frames when the bar width changes (rotation / Split View)
    // so capsule geometry stays accurate rather than pinned to the previous orientation.
    if (state.lastBarWidth > 1.0 && fabs(state.lastBarWidth - barW) > 1.0) {
        [state.savedButtonFrames removeAllObjects];
    }
    state.lastBarWidth = barW;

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
            BOOL isPlus = KyoTokIsPlusButton(btn);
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
    state.pillPanGesture.enabled = pillOn && selectedButton != nil;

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

    state.lastCapsuleFrame = capsuleFrame;

    CGFloat radius = (radiusSetting > 0.5)
        ? MIN(radiusSetting, capsuleFrame.size.height * 0.5)
        : (capsuleFrame.size.height * 0.5);

    state.shadowHost.hidden = !shadowOn;
    if (!state.isDraggingPill) {
        state.shadowHost.bounds = CGRectMake(0.0, 0.0, capsuleFrame.size.width, capsuleFrame.size.height);
        state.shadowHost.center = CGPointMake(CGRectGetMidX(capsuleFrame), CGRectGetMidY(capsuleFrame));
        if (shadowOn) {
            state.shadowHost.layer.shadowPath =
                [UIBezierPath bezierPathWithRoundedRect:state.shadowHost.bounds cornerRadius:radius].CGPath;
        }
    }

    state.glassView.hidden = NO;
    if (!state.isDraggingPill) {
        state.glassView.bounds = CGRectMake(0.0, 0.0, capsuleFrame.size.width, capsuleFrame.size.height);
        state.glassView.center = CGPointMake(CGRectGetMidX(capsuleFrame), CGRectGetMidY(capsuleFrame));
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

    if (state.pillView.superview != state.glassView.contentView) {
        [state.glassView.contentView addSubview:state.pillView];
    } else if (state.glassView.contentView.subviews.lastObject != state.pillView) {
        [state.glassView.contentView bringSubviewToFront:state.pillView];
    }

    state.pillView.hidden = !(pillOn && selectedIndex >= 0);
    if (state.isDraggingPill) return;
    if (state.pillView.hidden) {
        KyoTokResetPillMotion(state);
        return;
    }
    state.pillView.alpha = 1.0;

    CGFloat slotW = capsuleFrame.size.width / (CGFloat)buttons.count;
    CGFloat pillW = MAX(32.0, slotW - 8.0);
    CGFloat pillH = MAX(32.0, capsuleFrame.size.height - 8.0);
    CGFloat minCX = 4.0 + pillW * 0.5;
    CGFloat maxCX = capsuleFrame.size.width - 4.0 - pillW * 0.5;
    CGFloat rawCX = CGRectGetMidX(selectedButton.frame) - capsuleFrame.origin.x;
    CGFloat targetCX = MAX(minCX, MIN(maxCX, rawCX));
    CGRect target = CGRectMake(targetCX - pillW * 0.5, (capsuleFrame.size.height - pillH) * 0.5, pillW, pillH);
    state.pillView.layer.cornerRadius = MAX(8.0, radius - 4.0);
    state.pillView.backgroundColor = lightMode
        ? [UIColor colorWithWhite:0.0 alpha:MIN(0.32, pillAlpha * 0.58)]
        : [UIColor colorWithWhite:1.0 alpha:pillAlpha];
    state.pillView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:lightMode ? 0.28 : 0.14].CGColor;

    BOOL targetMatches = KyoTokRectsClose(state.pillTarget, target, 0.5);
    BOOL selectionChanged = state.lastSelectedIndex != selectedIndex;
    if (state.hasPlacedPill && targetMatches && !selectionChanged) {
        if (state.pillAnimator) return;
        BOOL geometryMatches =
            fabs(state.pillView.center.x - CGRectGetMidX(target)) <= 0.5 &&
            fabs(state.pillView.center.y - CGRectGetMidY(target)) <= 0.5 &&
            fabs(CGRectGetWidth(state.pillView.bounds) - pillW) <= 0.5 &&
            fabs(CGRectGetHeight(state.pillView.bounds) - pillH) <= 0.5 &&
            CGAffineTransformIsIdentity(state.pillView.transform) &&
            CGAffineTransformIsIdentity(state.glassView.transform) &&
            CGAffineTransformIsIdentity(state.shadowHost.transform);
        if (geometryMatches) return;
    }

    BOOL shouldAnimate = state.hasPlacedPill && (animated || selectionChanged) && !UIAccessibilityIsReduceMotionEnabled();
    state.hasPlacedPill = YES;
    state.pillTarget = target;
    state.lastSelectedIndex = selectedIndex;

    if (state.pillAnimator) {
        CALayer *pillPres = state.pillView.layer.presentationLayer;
        CGPoint pillCenter = pillPres ? pillPres.position : state.pillView.center;
        CGRect pillBounds = (pillPres && !CGRectIsEmpty(pillPres.bounds)) ? pillPres.bounds : state.pillView.bounds;
        CATransform3D pillT = pillPres ? pillPres.transform : state.pillView.layer.transform;
        CALayer *glassPres = state.glassView.layer.presentationLayer;
        CATransform3D glassT = glassPres ? glassPres.transform : state.glassView.layer.transform;
        CALayer *shadowPres = state.shadowHost.layer.presentationLayer;
        CATransform3D shadowT = shadowPres ? shadowPres.transform : state.shadowHost.layer.transform;
        [state.pillAnimator stopAnimation:YES];
        state.pillAnimator = nil;
        UIView *p = state.pillView;
        UIView *g = state.glassView;
        UIView *s = state.shadowHost;
        [UIView performWithoutAnimation:^{
            p.layer.transform = pillT;
            p.bounds = pillBounds;
            p.center = pillCenter;
            g.layer.transform = glassT;
            s.layer.transform = shadowT;
        }];
    }
    UIView *pill = state.pillView;
    UIView *glass = state.glassView;
    UIView *shadow = state.shadowHost;
    void (^placePill)(void) = ^{
        pill.transform = CGAffineTransformIdentity;
        pill.bounds = CGRectMake(0.0, 0.0, pillW, pillH);
        pill.center = CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target));
        glass.transform = CGAffineTransformIdentity;
        shadow.transform = CGAffineTransformIdentity;
    };
    if (!shouldAnimate) {
        [UIView performWithoutAnimation:placePill];
        return;
    }

    UIViewPropertyAnimator *animator = [[UIViewPropertyAnimator alloc] initWithDuration:0.32
                                                                          dampingRatio:0.82
                                                                            animations:placePill];
    __weak KyoTokTabBarGlassState *weakState = state;
    __weak UIViewPropertyAnimator *weakAnimator = animator;
    [animator addCompletion:^(__unused UIViewAnimatingPosition position) {
        KyoTokTabBarGlassState *strongState = weakState;
        if (strongState && strongState.pillAnimator == weakAnimator) {
            strongState.pillAnimator = nil;
        }
    }];
    state.pillAnimator = animator;
    [animator startAnimation];
}

void KyoTokApplyTabBarGlassToAll(BOOL animated) {
    for (TTKTabBar *tabBar in [KyoTokActiveTabBars() allObjects]) {
        KyoTokApplyTabBarGlass(tabBar, animated);
    }
}

void KyoTokSyncTabBarSelectionCommitted(TTKTabBarController *controller, BOOL selectionChanged, BOOL animated) {
    if (!controller) return;
    KyoTokPrivacyTabSelectionDidChange(controller);
    if (!KyoTokTabBarGlassAllowed()) return;
    for (TTKTabBar *target in KyoTokAllBarsForController(controller)) {
        KyoTokTabBarGlassState *state = KyoTokGetTabBarGlassState(target, YES);
        state.controller = controller;
        if (selectionChanged) {
            KyoTokClearButtonHint(state);
        }
        KyoTokApplyTabBarGlass(target, animated);
        KyoTokScheduleReconcile(target, state, animated);
    }
}

void KyoTokSyncTabBarSelectionForTab(TTKTabBarController *controller, id selectedTab, BOOL animated) {
    if (!controller) return;
    KyoTokPrivacyTabSelectionDidChange(controller);
    if (!KyoTokTabBarGlassAllowed()) return;
    UIView *explicitBtn = [selectedTab isKindOfClass:[UIView class]] ? (UIView *)selectedTab : nil;
    for (TTKTabBar *target in KyoTokAllBarsForController(controller)) {
        KyoTokTabBarGlassState *state = KyoTokGetTabBarGlassState(target, YES);
        state.controller = controller;
        if (explicitBtn && !KyoTokIsPlusButton(explicitBtn)) {
            KyoTokRecordButtonHint(target, state, explicitBtn, 0.55);
        }
        KyoTokApplyTabBarGlass(target, animated);
        KyoTokScheduleReconcile(target, state, animated);
    }
}

void KyoTokSyncTabBarSelection(TTKTabBarController *controller, BOOL animated) {
    KyoTokSyncTabBarSelectionCommitted(controller, YES, animated);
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
    BOOL wasVisible = self.alpha > 0.05;
    if (!KyoTokSettingOLEDAlpha && [KyoTokSettings boolForKey:@"oled_dim"] &&
        !KyoTokHasDimmedAncestor(self) && alpha > KyoTokOLEDBarAlpha) {
        alpha = KyoTokOLEDBarAlpha;
    }
    %orig(alpha);
    BOOL isVisible = self.alpha > 0.05;
    if (wasVisible != isVisible) {
        KyoTokApplyTabBarGlass(self, NO);
        if (isVisible) {
            KyoTokTabBarGlassState *state = KyoTokGetTabBarGlassState(self, NO);
            if (state) KyoTokScheduleReconcile(self, state, NO);
        }
    }
}

- (void)setHidden:(BOOL)hidden {
    BOOL changed = self.hidden != hidden;
    %orig(hidden);
    if (changed) {
        KyoTokApplyTabBarGlass(self, NO);
        if (!hidden) {
            KyoTokTabBarGlassState *state = KyoTokGetTabBarGlassState(self, NO);
            if (state) KyoTokScheduleReconcile(self, state, NO);
        }
    }
}

- (void)didMoveToWindow {
    %orig;
    KyoTokApplyTabBarGlass(self, NO);
    if (self.window) {
        KyoTokTabBarGlassState *state = KyoTokGetTabBarGlassState(self, NO);
        if (state) KyoTokScheduleReconcile(self, state, NO);
    }
}

- (void)setButtons:(NSArray *)buttons {
    %orig(buttons);
    KyoTokTabBarGlassState *state = KyoTokGetTabBarGlassState(self, NO);
    if (state) {
        NSSet *newSet = [buttons isKindOfClass:[NSArray class]] ? [NSSet setWithArray:buttons] : nil;
        NSArray<UIView *> *saved = [[state.savedButtonFrames keyEnumerator] allObjects];
        for (UIView *btn in saved) {
            if (!newSet || ![newSet containsObject:btn]) {
                [state.savedButtonFrames removeObjectForKey:btn];
            }
        }
        KyoTokScheduleReconcile(self, state, NO);
    }
}

- (void)updateLiquidGlassSelectionIndicatorWithSelectedButton:(UIView *)selectedButton animated:(BOOL)animated {
    %orig(selectedButton, animated);
    if (!KyoTokTabBarGlassAllowed()) return;
    [KyoTokActiveTabBars() addObject:self];
    KyoTokTabBarGlassState *state = KyoTokGetTabBarGlassState(self, YES);
    if ([selectedButton isKindOfClass:[UIView class]] && !KyoTokIsPlusButton(selectedButton)) {
        KyoTokRecordButtonHint(self, state, selectedButton, 0.45);
    } else if (!selectedButton) {
        KyoTokClearButtonHint(state);
    }
    KyoTokApplyTabBarGlass(self, animated);
    KyoTokScheduleReconcile(self, state, animated);
}

- (void)updateLiquidGlassSelectionIndicatorForDeferredPrimarySwitchWithSelectedButton:(UIView *)selectedButton animated:(BOOL)animated {
    %orig(selectedButton, animated);
    if (!KyoTokTabBarGlassAllowed()) return;
    [KyoTokActiveTabBars() addObject:self];
    KyoTokTabBarGlassState *state = KyoTokGetTabBarGlassState(self, YES);
    if ([selectedButton isKindOfClass:[UIView class]] && !KyoTokIsPlusButton(selectedButton)) {
        KyoTokRecordButtonHint(self, state, selectedButton, 0.55);
    } else if (!selectedButton) {
        KyoTokClearButtonHint(state);
    }
    KyoTokApplyTabBarGlass(self, animated);
    KyoTokScheduleReconcile(self, state, animated);
}

%end

%hook TTKTabBarController

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    [KyoTokActiveTabBarControllers() addObject:self];
    KyoTokApplyOLEDToTabBarController(self, [KyoTokSettings boolForKey:@"oled_dim"]);
    KyoTokSyncTabBarSelection(self, NO);
}

- (void)viewDidLayoutSubviews {
    %orig;
    [KyoTokActiveTabBarControllers() addObject:self];
    if ([KyoTokSettings boolForKey:@"oled_dim"]) {
        KyoTokApplyOLEDToTabBarController(self, YES);
    }
    KyoTokPrivacyTabSelectionDidChange(self);
    if (KyoTokTabBarGlassAllowed()) {
        for (TTKTabBar *bar in KyoTokAllBarsForController(self)) {
            KyoTokGetTabBarGlassState(bar, YES).controller = self;
            KyoTokApplyTabBarGlass(bar, NO);
        }
    }
}

- (void)tabBarDidLayoutButtons {
    %orig;
    [KyoTokActiveTabBarControllers() addObject:self];
    if ([KyoTokSettings boolForKey:@"oled_dim"]) {
        KyoTokApplyOLEDToTabBarController(self, YES);
    }
    KyoTokPrivacyTabSelectionDidChange(self);
    if (KyoTokTabBarGlassAllowed()) {
        for (TTKTabBar *bar in KyoTokAllBarsForController(self)) {
            KyoTokGetTabBarGlassState(bar, YES).controller = self;
            KyoTokApplyTabBarGlass(bar, NO);
        }
    }
}

- (void)updateSelectedButtonType:(NSInteger)type {
    %orig(type);
    KyoTokTriggerTabHapticIfEnabled();
    UIView *targetBtn = nil;
    if ([self respondsToSelector:@selector(buttonForType:)]) {
        id candidate = [(id<KyoTokTTKTabBarControllerInfo>)self buttonForType:type];
        if ([candidate isKindOfClass:[UIView class]] && !KyoTokIsPlusButton((UIView *)candidate)) {
            targetBtn = (UIView *)candidate;
        }
    }
    KyoTokSyncTabBarSelectionForTab(self, targetBtn, YES);
}

- (void)setSelectedButtonType:(NSInteger)type {
    %orig(type);
    UIView *targetBtn = nil;
    if ([self respondsToSelector:@selector(buttonForType:)]) {
        id candidate = [(id<KyoTokTTKTabBarControllerInfo>)self buttonForType:type];
        if ([candidate isKindOfClass:[UIView class]] && !KyoTokIsPlusButton((UIView *)candidate)) {
            targetBtn = (UIView *)candidate;
        }
    }
    KyoTokSyncTabBarSelectionForTab(self, targetBtn, YES);
}

- (void)applyForegroundTabVisualSelection:(id)tab {
    %orig(tab);
    KyoTokSyncTabBarSelectionForTab(self, tab, YES);
}

- (void)updateLiquidGlassSelectionIndicatorWithSelectedTab:(id)tab animated:(BOOL)animated {
    %orig(tab, animated);
    KyoTokSyncTabBarSelectionForTab(self, tab, animated);
}

- (void)refreshTabbarThemeForSelectedButton {
    %orig;
    [KyoTokActiveTabBarControllers() addObject:self];
    if ([KyoTokSettings boolForKey:@"oled_dim"]) {
        KyoTokApplyOLEDToTabBarController(self, YES);
    }
    KyoTokPrivacyTabSelectionDidChange(self);
    if (KyoTokTabBarGlassAllowed()) {
        for (TTKTabBar *bar in KyoTokAllBarsForController(self)) {
            KyoTokTabBarGlassState *state = KyoTokGetTabBarGlassState(bar, YES);
            state.controller = self;
            KyoTokApplyTabBarGlass(bar, YES);
            KyoTokScheduleReconcile(bar, state, YES);
        }
    }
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

- (void)updateWithStatus:(NSInteger)status animation:(BOOL)animation {
    %orig(status, animation);
    if (!KyoTokTabBarGlassAllowed() || KyoTokIsPlusButton(self)) return;
    Class barClass = KyoTokTTKTabBarClass();
    UIView *sup = self.superview;
    if (!barClass || ![sup isKindOfClass:barClass]) return;
    TTKTabBar *tb = (TTKTabBar *)sup;
    KyoTokTabBarGlassState *state = KyoTokGetTabBarGlassState(tb, YES);
    if (state.isDraggingPill) return;
    if ((status & ~1L) == 2L) {
        if (state.hintedButton && state.hintedButton != self) {
            BOOL hintFresh = (CACurrentMediaTime() - state.hintTimestamp) <= state.hintTTL;
            if (hintFresh) {
                TTKTabBarController *controller = KyoTokTabControllerForBar(tb, state);
                NSArray<UIView *> *buttons = KyoTokSortedVisibleTabButtons(tb, state);
                UIView *typeBtn = controller ? KyoTokTabButtonForSelectedType(controller, buttons) : nil;
                if (typeBtn == state.hintedButton) {
                    KyoTokScheduleReconcile(tb, state, animation);
                    return;
                }
            }
        }
        KyoTokRecordButtonHint(tb, state, self, 0.35);
        KyoTokApplyTabBarGlass(tb, animation);
        KyoTokScheduleReconcile(tb, state, animation);
    } else if (status == 1L && state.hintedButton == self) {
        KyoTokClearButtonHint(state);
        KyoTokApplyTabBarGlass(tb, animation);
        KyoTokScheduleReconcile(tb, state, animation);
    }
}

%end

%hook TTKTabBarManager

- (void)p_scheduleDeferredPageSwitch:(id)pending {
    if (!pending || !KyoTokTabBarGlassAllowed() || ![KyoTokSettings tabGlassPillEnabled]) {
        %orig(pending);
        return;
    }
    SEL setSel = @selector(setPendingPageSwitch:);
    SEL commitSel = @selector(p_commitPendingPageSwitch:);
    if (![self respondsToSelector:setSel] || ![self respondsToSelector:commitSel]) {
        %orig(pending);
        return;
    }
    id prev = [self respondsToSelector:@selector(pendingPageSwitch)] ? [self pendingPageSwitch] : nil;
    if (prev) {
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:commitSel object:prev];
    }
    [self setPendingPageSwitch:pending];
    // Give Core Animation a full frame commit before the target tab (notably Profile)
    // runs synchronous view loading/layout on the main thread; TikTok's original 0.0s
    // delay can fire before the pill animation reaches the render server.
    [self performSelector:commitSel
               withObject:pending
               afterDelay:0.032
                  inModes:@[NSRunLoopCommonModes]];
}

%end

%end

void KyoTokInitTabBarHooks(void) {
    %init(TabBarHooks);
}
