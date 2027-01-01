#import "KyoTokUIPrivate.h"
#import "KyoTokHooksPrivate.h"
#import "KyoTokScreenTime.h"
#import "KyoTokPrivacyLock.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface KyoTokGlassPanel ()
@property (nonatomic, strong) LAContext *settingsAuthentication;
@end

@interface KyoTokFloatingToggle : KyoTokGlassCircleButton
@property (nonatomic, weak) KyoTokGlassPanel *panel;
@end

@implementation KyoTokFloatingToggle

- (instancetype)init {
    self = [super initWithSymbol:@"slider.horizontal.3" pointSize:16.5 label:KyoTokL(@"Открыть KyoTok", @"Open KyoTok")];
    if (!self) return nil;
    [self addTarget:self action:@selector(openPanel) forControlEvents:UIControlEventTouchUpInside];
    return self;
}

- (void)openPanel {
    [self.panel setVisible:YES animated:YES];
}

@end

static KyoTokOverlayWindow *KyoTokSharedOverlayWindow = nil;
static BOOL KyoTokPendingPresent = NO;
static __weak UIView *KyoTokActiveToastView = nil;
static NSUInteger KyoTokToastGeneration = 0;
static __weak UIControl *KyoTokLaunchMutePillView = nil;
static BOOL KyoTokPendingLaunchMutePill = NO;
static __weak UIView *KyoTokHoldSpeedPillView = nil;
static __weak UILabel *KyoTokHoldSpeedPillLabel = nil;

@implementation KyoTokGlassPanel

+ (void)install {
    dispatch_async(dispatch_get_main_queue(), ^{
        [self installAttempt:0];
    });
}

+ (void)present {
    dispatch_async(dispatch_get_main_queue(), ^{
        KyoTokGlassPanel *panel = [self installedPanel];
        if (!panel) {
            KyoTokPendingPresent = YES;
            [self installAttempt:0];
            return;
        }
        [panel setVisible:YES animated:YES];
    });
}

+ (void)dismiss {
    dispatch_async(dispatch_get_main_queue(), ^{
        KyoTokPendingPresent = NO;
        KyoTokGlassPanel *panel = [self installedPanel];
        if (panel) {
            [panel setVisible:NO animated:YES];
        }
    });
}

+ (void)showToast:(NSString *)message {
    if (!message.length) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!KyoTokSharedOverlayWindow) return;
        UIView *host = KyoTokSharedOverlayWindow.rootViewController.view;
        if (!host) return;

        [KyoTokActiveToastView removeFromSuperview];
        NSUInteger gen = ++KyoTokToastGeneration;

        UIVisualEffect *effect = KyoTokFloatingGlassEffect(NO);
        UIView *toast = nil;
        UIView *content = nil;
        if (effect) {
            UIVisualEffectView *ev = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark]];
            ev.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
            UIView *scrim = [[UIView alloc] initWithFrame:ev.contentView.bounds];
            scrim.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
            scrim.backgroundColor = [UIColor colorWithWhite:0.04 alpha:0.35];
            scrim.userInteractionEnabled = NO;
            [ev.contentView addSubview:scrim];
            toast = ev;
            content = ev.contentView;
        } else {
            UIView *solid = [[UIView alloc] initWithFrame:CGRectZero];
            solid.backgroundColor = [UIColor colorWithRed:0.14 green:0.145 blue:0.16 alpha:0.96];
            toast = solid;
            content = solid;
        }
        toast.layer.cornerCurve = kCACornerCurveContinuous;
        toast.layer.cornerRadius = 18.0;
        toast.layer.borderWidth = 0.5;
        toast.layer.borderColor = KyoTokCardBorderColor().CGColor;
        toast.clipsToBounds = YES;
        toast.userInteractionEnabled = NO;
        toast.alpha = 0.0;
        toast.transform = KyoTokReduceMotion()
            ? CGAffineTransformIdentity
            : CGAffineTransformConcat(CGAffineTransformMakeScale(0.95, 0.95),
                                      CGAffineTransformMakeTranslation(0.0, -8.0));
        toast.translatesAutoresizingMaskIntoConstraints = NO;

        UILabel *label = [[UILabel alloc] initWithFrame:CGRectZero];
        label.text = message;
        label.font = KyoTokRoundedFont(13.5, UIFontWeightSemibold);
        label.textColor = KyoTokTextPrimary();
        label.textAlignment = NSTextAlignmentCenter;
        label.userInteractionEnabled = NO;
        label.translatesAutoresizingMaskIntoConstraints = NO;
        [content addSubview:label];

        [host addSubview:toast];
        KyoTokActiveToastView = toast;

        [NSLayoutConstraint activateConstraints:@[
            [toast.bottomAnchor constraintEqualToAnchor:host.safeAreaLayoutGuide.bottomAnchor constant:-76.0],
            [toast.centerXAnchor constraintEqualToAnchor:host.centerXAnchor],
            [toast.heightAnchor constraintEqualToConstant:36.0],
            [toast.widthAnchor constraintLessThanOrEqualToAnchor:host.widthAnchor constant:-32.0],

            [label.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16.0],
            [label.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-16.0],
            [label.centerYAnchor constraintEqualToAnchor:content.centerYAnchor],
        ]];

        if (KyoTokReduceMotion()) {
            [UIView animateWithDuration:0.14 animations:^{
                toast.alpha = 1.0;
            }];
        } else {
            UIViewPropertyAnimator *inAnim =
                [[UIViewPropertyAnimator alloc] initWithDuration:0.0
                                                timingParameters:KyoTokSpringTiming(0.88, 0.22)];
            [inAnim addAnimations:^{
                toast.alpha = 1.0;
                toast.transform = CGAffineTransformIdentity;
            }];
            [inAnim startAnimation];
        }

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.8 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            if (gen != KyoTokToastGeneration) return;
            if (KyoTokReduceMotion()) {
                [UIView animateWithDuration:0.15 animations:^{
                    toast.alpha = 0.0;
                } completion:^(BOOL finished) {
                    [toast removeFromSuperview];
                }];
            } else {
                UIViewPropertyAnimator *outAnim =
                    [[UIViewPropertyAnimator alloc] initWithDuration:0.18
                                                    timingParameters:KyoTokEaseOutTiming()];
                [outAnim addAnimations:^{
                    toast.alpha = 0.0;
                    toast.transform = CGAffineTransformConcat(CGAffineTransformMakeScale(0.96, 0.96),
                                                              CGAffineTransformMakeTranslation(0.0, -6.0));
                }];
                [outAnim addCompletion:^(UIViewAnimatingPosition finalPosition) {
                    [toast removeFromSuperview];
                }];
                [outAnim startAnimation];
            }
        });
    });
}

+ (void)handleLaunchMutePillTap {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h impactOccurred];
    KyoTokDisarmLaunchMute(YES);
}

+ (void)setLaunchMutePillVisible:(BOOL)visible {
    dispatch_async(dispatch_get_main_queue(), ^{
        KyoTokPendingLaunchMutePill = visible;
        if (!KyoTokSharedOverlayWindow) return;
        UIView *host = KyoTokSharedOverlayWindow.rootViewController.view;
        if (!host) return;

        UIControl *existing = KyoTokLaunchMutePillView;
        if (!visible) {
            if (!existing) return;
            [UIView animateWithDuration:0.18 animations:^{
                existing.alpha = 0.0;
                existing.transform = CGAffineTransformMakeScale(0.92, 0.92);
            } completion:^(BOOL finished) {
                [existing removeFromSuperview];
            }];
            return;
        }
        if (existing && existing.superview) return;

        KyoTokSpringControl *pill = [[KyoTokSpringControl alloc] initWithFrame:CGRectZero];
        pill.translatesAutoresizingMaskIntoConstraints = NO;
        pill.backgroundColor = [UIColor colorWithRed:0.08 green:0.09 blue:0.11 alpha:0.78];
        pill.layer.cornerCurve = kCACornerCurveContinuous;
        pill.layer.cornerRadius = 17.0;
        pill.layer.borderWidth = 0.5;
        pill.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.20].CGColor;
        pill.alpha = 0.0;
        pill.transform = CGAffineTransformMakeScale(0.92, 0.92);
        [pill addTarget:self action:@selector(handleLaunchMutePillTap) forControlEvents:UIControlEventTouchUpInside];

        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:13.0 weight:UIImageSymbolWeightSemibold];
        UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"speaker.slash.fill" withConfiguration:cfg]];
        icon.tintColor = KyoTokTextPrimary();
        icon.userInteractionEnabled = NO;
        icon.translatesAutoresizingMaskIntoConstraints = NO;

        UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectZero];
        lbl.text = KyoTokL(@"Звук выкл", @"Muted");
        lbl.font = KyoTokRoundedFont(12.5, UIFontWeightSemibold);
        lbl.textColor = KyoTokTextPrimary();
        lbl.userInteractionEnabled = NO;
        lbl.translatesAutoresizingMaskIntoConstraints = NO;

        [pill addSubview:icon];
        [pill addSubview:lbl];

        KyoTokGlassPanel *panel = [self installedPanel];
        if (panel) {
            [host insertSubview:pill belowSubview:panel];
        } else {
            [host addSubview:pill];
        }
        KyoTokLaunchMutePillView = pill;

        [NSLayoutConstraint activateConstraints:@[
            [pill.leadingAnchor constraintEqualToAnchor:host.safeAreaLayoutGuide.leadingAnchor constant:14.0],
            [pill.topAnchor constraintEqualToAnchor:host.safeAreaLayoutGuide.topAnchor constant:54.0],
            [pill.heightAnchor constraintEqualToConstant:34.0],

            [icon.leadingAnchor constraintEqualToAnchor:pill.leadingAnchor constant:11.0],
            [icon.centerYAnchor constraintEqualToAnchor:pill.centerYAnchor],
            [lbl.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:6.0],
            [lbl.trailingAnchor constraintEqualToAnchor:pill.trailingAnchor constant:-12.0],
            [lbl.centerYAnchor constraintEqualToAnchor:pill.centerYAnchor],
        ]];

        [UIView animateWithDuration:0.22 animations:^{
            pill.alpha = 1.0;
            pill.transform = CGAffineTransformIdentity;
        }];
    });
}

+ (void)setHoldSpeedIndicatorRate:(double)rate visible:(BOOL)visible {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!KyoTokSharedOverlayWindow) return;
        UIView *host = KyoTokSharedOverlayWindow.rootViewController.view;
        if (!host) return;

        UIView *pill = KyoTokHoldSpeedPillView;
        if (!visible) {
            if (!pill) return;
            [UIView animateWithDuration:0.14 animations:^{
                pill.alpha = 0.0;
            } completion:^(BOOL finished) {
                if (pill.alpha < 0.05) {
                    pill.hidden = YES;
                }
            }];
            return;
        }

        if (!pill) {
            UIView *container = [[UIView alloc] initWithFrame:CGRectZero];
            container.translatesAutoresizingMaskIntoConstraints = NO;
            container.backgroundColor = [UIColor colorWithRed:0.06 green:0.07 blue:0.09 alpha:0.80];
            container.layer.cornerCurve = kCACornerCurveContinuous;
            container.layer.cornerRadius = 15.0;
            container.layer.borderWidth = 0.5;
            container.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.22].CGColor;
            container.userInteractionEnabled = NO;
            container.alpha = 0.0;

            UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectZero];
            lbl.font = [UIFont monospacedDigitSystemFontOfSize:13.0 weight:UIFontWeightBold];
            lbl.textColor = [UIColor whiteColor];
            lbl.textAlignment = NSTextAlignmentCenter;
            lbl.userInteractionEnabled = NO;
            lbl.translatesAutoresizingMaskIntoConstraints = NO;
            [container addSubview:lbl];

            [host addSubview:container];
            [NSLayoutConstraint activateConstraints:@[
                [container.centerXAnchor constraintEqualToAnchor:host.centerXAnchor],
                [container.topAnchor constraintEqualToAnchor:host.safeAreaLayoutGuide.topAnchor constant:54.0],
                [container.heightAnchor constraintEqualToConstant:30.0],
                [lbl.leadingAnchor constraintEqualToAnchor:container.leadingAnchor constant:13.0],
                [lbl.trailingAnchor constraintEqualToAnchor:container.trailingAnchor constant:-13.0],
                [lbl.centerYAnchor constraintEqualToAnchor:container.centerYAnchor],
            ]];
            pill = container;
            KyoTokHoldSpeedPillView = container;
            KyoTokHoldSpeedPillLabel = lbl;
        }

        KyoTokHoldSpeedPillLabel.text = [NSString stringWithFormat:@"%.2g× ⏩", rate];
        pill.hidden = NO;
        [UIView animateWithDuration:0.12 animations:^{
            pill.alpha = 1.0;
        }];
    });
}

+ (KyoTokGlassPanel *)installedPanel {
    if (!KyoTokSharedOverlayWindow) return nil;
    UIView *root = KyoTokSharedOverlayWindow.rootViewController.view;
    for (UIView *view in root.subviews) {
        if ([view isKindOfClass:[KyoTokGlassPanel class]]) {
            return (KyoTokGlassPanel *)view;
        }
    }
    return nil;
}

+ (void)installAttempt:(NSInteger)attempt {
    if (KyoTokSharedOverlayWindow) {
        if (KyoTokPendingPresent) {
            KyoTokPendingPresent = NO;
            [[self installedPanel] setVisible:YES animated:YES];
        }
        return;
    }

    UIWindow *host = nil;
    UIWindowScene *scene = nil;
    for (UIScene *candidate in UIApplication.sharedApplication.connectedScenes) {
        if (![candidate isKindOfClass:[UIWindowScene class]]) continue;
        UIWindowScene *windowScene = (UIWindowScene *)candidate;
        for (UIWindow *window in windowScene.windows) {
            if (!window.hidden && window.rootViewController &&
                ![window.rootViewController isKindOfClass:[KyoTokOverlayController class]]) {
                host = window;
                scene = windowScene;
                break;
            }
        }
        if (host) break;
    }
    if (!host || !scene) {
        if (attempt < 60) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                [self installAttempt:attempt + 1];
            });
        }
        return;
    }

    KyoTokOverlayController *root = [[KyoTokOverlayController alloc] init];
    KyoTokOverlayWindow *overlay = [[KyoTokOverlayWindow alloc] initWithWindowScene:scene];
    overlay.rootViewController = root;
    overlay.windowLevel = UIWindowLevelAlert + 1.0;
    overlay.backgroundColor = [UIColor clearColor];
    overlay.hidden = NO;
    KyoTokSharedOverlayWindow = overlay;

    KyoTokGlassPanel *panel = [[KyoTokGlassPanel alloc] initWithFrame:overlay.bounds];
    panel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    panel.hidden = YES;
    panel.alpha = 0.0;
    panel.panelVisible = NO;
    [panel.bannerView setAnimating:NO];
    [root.view addSubview:panel];

    KyoTokPetView *overlayPet = [[KyoTokPetView alloc] initWithMode:KyoTokPetModeOverlay];
    panel.overlayPetView = overlayPet;
    [root.view insertSubview:overlayPet belowSubview:panel];
    [overlayPet setRunning:YES];

    KyoTokFloatingToggle *toggle = [[KyoTokFloatingToggle alloc] init];
    toggle.translatesAutoresizingMaskIntoConstraints = NO;
    toggle.panel = panel;
    toggle.hidden = YES;
    toggle.alpha = 0.0;
    toggle.userInteractionEnabled = NO;
    panel.floatingToggle = toggle;
    [root.view addSubview:toggle];
    [NSLayoutConstraint activateConstraints:@[
        [toggle.topAnchor constraintEqualToAnchor:root.view.safeAreaLayoutGuide.topAnchor constant:8.0],
        [toggle.trailingAnchor constraintEqualToAnchor:root.view.safeAreaLayoutGuide.trailingAnchor constant:-16.0],
        [toggle.widthAnchor constraintEqualToConstant:38.0],
        [toggle.heightAnchor constraintEqualToConstant:38.0],
    ]];

    if (KyoTokPendingPresent) {
        KyoTokPendingPresent = NO;
        [panel setVisible:YES animated:YES];
    } else if (![KyoTokSettings hasCompletedOnboarding]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.9 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            if (![KyoTokSettings hasCompletedOnboarding] && KyoTokSharedOverlayWindow) {
                UIView *hostView = KyoTokSharedOverlayWindow.rootViewController.view;
                if (hostView) {
                    [KyoTokOnboardingView presentInView:hostView onComplete:^{
                        KyoTokGlassPanel *p = [self installedPanel];
                        [p rebuildContent];
                    }];
                }
            }
        });
    }
    if (KyoTokPendingLaunchMutePill && KyoTokIsLaunchMuteActive()) {
        [self setLaunchMutePillVisible:YES];
    }
    os_log(OS_LOG_DEFAULT, "KyoTok panel installed");
}

- (void)setVisible:(BOOL)visible animated:(BOOL)animated {
    if (!visible) {
        [self.settingsAuthentication invalidate];
        self.settingsAuthentication = nil;
    } else if (!self.panelVisible && [KyoTokSettings boolForKey:@"lock_kyotok_settings_faceid"]) {
        if (self.settingsAuthentication) return;
        LAContext *context = [LAContext new];
        LAPolicy policy;
        BOOL noDeviceCredential;
        if (KyoTokAuthenticationPolicy(context, &policy, &noDeviceCredential)) {
            self.settingsAuthentication = context;
            __weak typeof(self) weakSelf = self;
            __weak LAContext *weakContext = context;
            [context evaluatePolicy:policy localizedReason:KyoTokTr(@"Открыть настройки KyoTok") reply:^(BOOL success, __unused NSError *error) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    KyoTokGlassPanel *panel = weakSelf;
                    LAContext *evaluated = weakContext;
                    if (!evaluated || panel.settingsAuthentication != evaluated) return;
                    panel.settingsAuthentication = nil;
                    if (success || ![KyoTokSettings boolForKey:@"lock_kyotok_settings_faceid"]) {
                        [panel applyVisibility:YES animated:animated];
                    }
                });
            }];
            return;
        }
        if (!noDeviceCredential) {
            [KyoTokGlassPanel showToast:KyoTokTr(@"Не удалось проверить устройство")];
            return;
        }
    }
    [self applyVisibility:visible animated:animated];
}

- (void)closeLockedSettingsOnBackground:(__unused NSNotification *)note {
    if (![KyoTokSettings boolForKey:@"lock_kyotok_settings_faceid"]) return;
    [self.window.rootViewController dismissViewControllerAnimated:NO completion:nil];
    [self setVisible:NO animated:NO];
}

- (void)hideLockedSettingsBeforeSnapshot:(NSNotification *)note {
    if (self.panelVisible) [self closeLockedSettingsOnBackground:note];
}

- (void)applyVisibility:(BOOL)visible animated:(BOOL)animated {
    BOOL interrupting = (self.panelAnimator != nil);
    if (self.panelAnimator) {
        [self.panelAnimator stopAnimation:YES];
        self.panelAnimator = nil;
    }

    self.panelVisible = visible;
    BOOL snowEnabled = [KyoTokSettings boolForKey:@"banner_snow"];
    BOOL petEnabled = [KyoTokSettings boolForKey:@"pet_enabled"];
    [self.bannerView setSnowVisible:snowEnabled];
    [self.bannerView setAnimating:(visible && self.activeSectionID == nil)];
    UIView *toggle = self.floatingToggle;
    KyoTokPetView *overlayPet = self.overlayPetView;
    BOOL reduced = KyoTokReduceMotion();

    CGAffineTransform triggerDelta = CGAffineTransformIdentity;
    if (!reduced && self.superview) {
        triggerDelta = KyoTokAnchoredStartTransform(toggle, self, self.superview, 0.94, 0.14);
    }

    if (visible) {
        BOOL wasHidden = self.hidden;
        self.hidden = NO;
        [overlayPet setRunning:NO];
        if (!reduced && wasHidden && !interrupting) {
            self.alpha = 0.0;
            self.transform = triggerDelta;
        }
        if (animated && wasHidden && !self.hasPresentedOnce) {
            self.hasPresentedOnce = YES;
            KyoTokRunInitialCascade(self.cascadeViews);
        }
    } else {
        toggle.hidden = YES;
        toggle.userInteractionEnabled = NO;
        overlayPet.hidden = !petEnabled;
        [overlayPet setRunning:petEnabled];
        [overlayPet clampToSuperviewAnimated:NO];
        for (UIView *subview in self.subviews.copy) {
            if ([subview isKindOfClass:[KyoTokModalPicker class]]) {
                [subview removeFromSuperview];
            }
        }
    }

    void (^changes)(void) = ^{
        self.alpha = visible ? 1.0 : 0.0;
        self.transform = (visible || reduced) ? CGAffineTransformIdentity : triggerDelta;
        toggle.alpha = 0.0;
        toggle.transform = CGAffineTransformIdentity;
        overlayPet.alpha = (!visible && petEnabled) ? 1.0 : 0.0;
    };
    void (^completion)(UIViewAnimatingPosition) = ^(UIViewAnimatingPosition pos) {
        self.panelAnimator = nil;
        if (self.panelVisible) {
            toggle.hidden = YES;
            overlayPet.hidden = YES;
            self.transform = CGAffineTransformIdentity;
        } else {
            self.hidden = YES;
            self.transform = CGAffineTransformIdentity;
            if (self.activeSectionID != nil) {
                self.activeSectionID = nil;
                [self updateTopBarForSectionAnimated:NO];
                [self rebuildContent];
            }
        }
    };

    if (animated) {
        if (reduced) {
            UIViewPropertyAnimator *anim =
                [[UIViewPropertyAnimator alloc] initWithDuration:0.15
                                                           curve:UIViewAnimationCurveEaseOut
                                                      animations:changes];
            [anim addCompletion:completion];
            self.panelAnimator = anim;
            [anim startAnimation];
        } else {
            UISpringTimingParameters *spring = visible
                ? KyoTokSpringTiming(0.88, 0.30)
                : KyoTokSpringTiming(0.96, 0.22);
            UIViewPropertyAnimator *anim =
                [[UIViewPropertyAnimator alloc] initWithDuration:0.0 timingParameters:spring];
            [anim addAnimations:changes];
            [anim addCompletion:completion];
            self.panelAnimator = anim;
            [anim startAnimation];
        }
    } else {
        changes();
        completion(UIViewAnimatingPositionEnd);
    }
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    [self buildGlass];
    [self buildScrollLayout];
    [self buildTopBarButtons];
    [self rebuildContent];
    UIPanGestureRecognizer *swipeBack =
        [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleSwipeBackPan:)];
    swipeBack.maximumNumberOfTouches = 1;
    swipeBack.cancelsTouchesInView = YES;
    swipeBack.delegate = self;
    [self addGestureRecognizer:swipeBack];
    self.swipeBackPan = swipeBack;
    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(handleSettingsNotification:)
                                               name:KyoTokSettingsDidChangeNotification
                                             object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(closeLockedSettingsOnBackground:)
                                               name:UIApplicationDidEnterBackgroundNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(hideLockedSettingsBeforeSnapshot:)
                                               name:UIApplicationWillResignActiveNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(hideLockedSettingsBeforeSnapshot:)
                                               name:UISceneWillDeactivateNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(handleScreenTimeChange:)
                                               name:KyoTokScreenTimeDidChangeNotification object:nil];
    return self;
}

- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

- (void)handleSettingsNotification:(NSNotification *)note {
    NSString *changed = note.userInfo[KyoTokChangedSettingKey];
    BOOL snowEnabled = [KyoTokSettings boolForKey:@"banner_snow"];
    BOOL petEnabled = [KyoTokSettings boolForKey:@"pet_enabled"];
    [self.bannerView setSnowVisible:snowEnabled];
    [self.bannerView setAnimating:(self.panelVisible && self.activeSectionID == nil)];
    if (!self.panelVisible) {
        self.overlayPetView.hidden = !petEnabled;
        self.overlayPetView.alpha = petEnabled ? 1.0 : 0.0;
        [self.overlayPetView setRunning:petEnabled];
    }
    if (self.activeSectionID == nil && changed.length > 0 &&
        ![changed isEqualToString:@"__reset__"] &&
        ![changed isEqualToString:@"__restore__"] &&
        ![changed isEqualToString:@"accent_color"]) {
        [self refreshHomeSectionCounts];
        return;
    }
    if ([changed hasPrefix:@"tabGlass_"]) {
        [self.tabGlassPreview refreshAnimated:YES];
        if ([changed isEqualToString:@"tabGlass_pill"] && [self.activeSectionID isEqualToString:@"tabbar_glass"]) {
            BOOL pillOn = [KyoTokSettings tabGlassPillEnabled];
            self.pillAlphaRowView.userInteractionEnabled = pillOn;
            [UIView animateWithDuration:0.20 animations:^{
                self.pillAlphaRowView.alpha = pillOn ? 1.0 : 0.42;
            }];
            return;
        }
        if ([changed isEqualToString:@"tabGlass_style"] ||
            [changed isEqualToString:@"tabGlass_theme"] ||
            [changed isEqualToString:@"tabGlass_tint"] ||
            [changed isEqualToString:@"tabGlass_reset"]) {
            if ([self.activeSectionID isEqualToString:@"tabbar_glass"] ||
                [self.activeSectionID isEqualToString:@"appearance"]) {
                [self rebuildContent];
            }
        }
        return;
    }
    if ([changed isEqualToString:@"__reset__"] ||
        [changed isEqualToString:@"__restore__"] ||
        [changed isEqualToString:@"accent_color"] ||
        (([changed isEqualToString:@"pet_id"] ||
          [changed isEqualToString:@"avatar_shape"] ||
          [changed isEqualToString:@"app_icon"] ||
          [changed isEqualToString:@"profile_effect"] ||
          [changed isEqualToString:@"nick_gradient"] ||
          [changed isEqualToString:@"nick_gradient_preset"] ||
          [changed isEqualToString:@"nick_gradient_scope"] ||
          [changed isEqualToString:@"liquid_glass_tabbar"] ||
          [changed isEqualToString:@"tabbar_matte_blur"]) &&
         ([self.activeSectionID isEqualToString:@"appearance"] ||
          [self.activeSectionID isEqualToString:@"tabbar_glass"])) ||
        (([changed isEqualToString:@"exp_glass_panels"] ||
          [changed hasPrefix:@"lg_"]) &&
         [self.activeSectionID isEqualToString:@"experimental"]) ||
        (([changed isEqualToString:@"region_code"] ||
          [changed isEqualToString:@"streak_payload"] ||
          [changed isEqualToString:@"auto_streak"] ||
          [changed isEqualToString:@"visual_streaks"] ||
          [changed isEqualToString:@"visual_streak_days"] ||
          [changed isEqualToString:@"visual_streak_mode"]) && [self.activeSectionID isEqualToString:@"privacy"]) ||
        (([changed isEqualToString:@"feed_filters"] ||
          [changed isEqualToString:@"hide_slideshows"]) && [self.activeSectionID isEqualToString:@"feed"]) ||
        (([changed isEqualToString:@"playback_rate"] ||
          [changed isEqualToString:@"hold_speed_rate"] ||
          [changed isEqualToString:@"hold_speed_enabled"]) && [self.activeSectionID isEqualToString:@"player"])) {
        [self rebuildContent];
    }
}

- (void)handleSettingsExportTap:(UIControl *)sender {
    UIViewController *presenter = self.window.rootViewController;
    if (!presenter || presenter.presentedViewController) return;
    NSError *error = nil;
    NSData *data = [KyoTokSettings settingsBackupDataWithError:&error];
    if (!data) {
        [KyoTokGlassPanel showToast:error.localizedDescription];
        return;
    }
    NSFileManager *files = NSFileManager.defaultManager;
    NSURL *directory = [[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES]
                        URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
    NSURL *output = [directory URLByAppendingPathComponent:KyoTokL(@"KyoTok Настройки.json", @"KyoTok Settings.json")];
    if (![files createDirectoryAtURL:directory withIntermediateDirectories:YES attributes:nil error:NULL] ||
        ![data writeToURL:output options:NSDataWritingAtomic error:NULL]) {
        [files removeItemAtURL:directory error:NULL];
        [KyoTokGlassPanel showToast:KyoTokTr(@"Не удалось записать настройки в резервную копию")];
        return;
    }
    UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:@[ output ] applicationActivities:nil];
    KyoTokAnchorPopover(sheet.popoverPresentationController, presenter, sender);
    sheet.completionWithItemsHandler = ^(__unused UIActivityType activity, __unused BOOL completed,
                                         __unused NSArray *items, NSError *shareError) {
        [files removeItemAtURL:directory error:NULL];
        if (shareError) [KyoTokGlassPanel showToast:KyoTokTr(@"Не удалось экспортировать файл")];
    };
    [presenter presentViewController:sheet animated:YES completion:nil];
}

static void KyoTokApplyRestoredAppIcon(void) {
    UIApplication *app = UIApplication.sharedApplication;
    KyoTokAppIconOption *icon = [KyoTokSettings activeAppIconOption];
    KyoTokAppIconOption *previous = [KyoTokSettings appIconForBundleName:app.alternateIconName];
    if (app.alternateIconName == icon.bundleIconName || [app.alternateIconName isEqualToString:icon.bundleIconName]) {
        [KyoTokGlassPanel showToast:KyoTokTr(@"Настройки восстановлены")];
        return;
    }
    if (!app.supportsAlternateIcons) {
        [KyoTokSettings setSelectedAppIconID:previous.identifier];
        [KyoTokGlassPanel showToast:KyoTokTr(@"Настройки восстановлены, но iOS не сменила иконку")];
        return;
    }
    [app setAlternateIconName:icon.bundleIconName completionHandler:^(NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error && [[KyoTokSettings selectedAppIconID] isEqualToString:icon.identifier]) {
                [KyoTokSettings setSelectedAppIconID:previous.identifier];
            }
            [KyoTokGlassPanel showToast:KyoTokTr(error ? @"Настройки восстановлены, но iOS не сменила иконку"
                                                       : @"Настройки восстановлены")];
        });
    }];
}

- (void)handleSettingsImportTap {
    __weak typeof(self) weakSelf = self;
    KyoTokPickFile(self.window.rootViewController, @[ UTTypeJSON ], ^(NSURL *url) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            BOOL scoped = [url startAccessingSecurityScopedResource];
            NSNumber *regular = nil;
            [url getResourceValue:&regular forKey:NSURLIsRegularFileKey error:NULL];
            NSFileHandle *handle = regular.boolValue ? [NSFileHandle fileHandleForReadingFromURL:url error:NULL] : nil;
            NSData *data = [handle readDataUpToLength:KyoTokSettingsBackupMaxBytes + 1 error:NULL];
            [handle closeAndReturnError:NULL];
            if (scoped) [url stopAccessingSecurityScopedResource];
            dispatch_async(dispatch_get_main_queue(), ^{
                KyoTokGlassPanel *panel = weakSelf;
                UIViewController *presenter = panel.window.rootViewController;
                if (!panel.panelVisible || !presenter || presenter.presentedViewController) return;
                if (!data.length || data.length > KyoTokSettingsBackupMaxBytes) {
                    [KyoTokGlassPanel showToast:KyoTokTr(@"Не удалось прочитать файл настроек")];
                    return;
                }
                UIAlertController *alert = [UIAlertController alertControllerWithTitle:KyoTokTr(@"Импорт настроек")
                    message:KyoTokTr(@"Заменить текущие настройки данными из резервной копии?") preferredStyle:UIAlertControllerStyleAlert];
                [alert addAction:[UIAlertAction actionWithTitle:KyoTokTr(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
                [alert addAction:[UIAlertAction actionWithTitle:KyoTokTr(@"Восстановить")
                                                         style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                    NSError *error = nil;
                    if ([KyoTokSettings restoreSettingsBackupData:data error:&error]) KyoTokApplyRestoredAppIcon();
                    else [KyoTokGlassPanel showToast:error.localizedDescription];
                }]];
                [presenter presentViewController:alert animated:YES completion:nil];
            });
        });
    });
}

- (void)handleScreenTimeChange:(__unused NSNotification *)note {
    if (!self.screenTimeRow) return;
    NSInteger limit = [KyoTokSettings screenTimeLimitMinutes];
    self.screenTimeRow.valueLabel.text = KyoTokScreenTimeSummary();
    self.screenTimeRow.subtitleLabel.text = limit > 0
        ? [NSString stringWithFormat:KyoTokTr(@"Дневной лимит: %ld мин"), (long)limit]
        : KyoTokTr(@"Дневной лимит выключен");
}

- (void)handleScreenTimeLimitTap {
    UIViewController *presenter = self.window.rootViewController;
    if (presenter.presentedViewController) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:KyoTokTr(@"Дневной лимит")
                                                                   message:KyoTokTr(@"Введите лимит в минутах (от 1 до 1440). 0 выключает напоминание.")
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.keyboardType = UIKeyboardTypeNumberPad;
        field.text = [NSString stringWithFormat:@"%ld", (long)[KyoTokSettings screenTimeLimitMinutes]];
    }];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokTr(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Применить", @"Apply")
                                             style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        NSString *text = weakAlert.textFields.firstObject.text ?: @"";
        NSScanner *scanner = [NSScanner scannerWithString:text];
        NSInteger minutes = 0;
        if (![scanner scanInteger:&minutes] || !scanner.isAtEnd || minutes < 0 || minutes > 1440) {
            [KyoTokGlassPanel showToast:KyoTokTr(@"Введите число от 0 до 1440")];
            return;
        }
        [KyoTokSettings setScreenTimeLimitMinutes:minutes];
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)handleClearSavedDMsTap {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:KyoTokTr(@"Очистить копии ЛС")
                                                                    message:KyoTokTr(@"Удалить сохранённые копии сообщений с этого устройства?")
                                                             preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokTr(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokTr(@"Очистить копии ЛС")
                                             style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *action) {
        KyoTokClearAntiRevokeCache();
        [KyoTokGlassPanel showToast:KyoTokTr(@"Копии ЛС очищены")];
    }]];
    [self.window.rootViewController presentViewController:alert animated:YES completion:nil];
}

- (void)handleSavedDMsTap {
    KyoTokPresentSavedDMs(self.window.rootViewController);
}

- (void)refreshHomeSectionCounts {
    UIColor *accent = KyoTokAccentColor();
    UIColor *muted = KyoTokTextMuted();
    for (NSString *sectionID in self.sectionRowsByID) {
        KyoTokNavRow *row = self.sectionRowsByID[sectionID];
        NSArray<KyoTokSettingItem *> *secItems = [KyoTokSettings itemsForSectionID:sectionID];
        NSUInteger activeCount = 0;
        for (KyoTokSettingItem *item in secItems) {
            if ([KyoTokSettings boolForKey:item.identifier]) activeCount++;
        }
        BOOL hasActive = (activeCount > 0);
        NSString *badge = secItems.count > 0
            ? [NSString stringWithFormat:@"%lu/%lu", (unsigned long)activeCount, (unsigned long)secItems.count]
            : @"";
        row.valueLabel.text = badge;
        row.valueLabel.textColor = hasActive ? accent : muted;
        row.iconView.tintColor = hasActive ? accent : [UIColor colorWithWhite:1.0 alpha:0.80];
        row.accessibilityValue = badge;
    }
}

- (void)buildGlass {
    UIVisualEffect *effect = KyoTokBackdropGlassEffect();
    if (effect) {
        self.glassView = [[UIVisualEffectView alloc] initWithEffect:effect];
        self.glassView.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
        self.glassView.frame = self.bounds;
        self.glassView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.glassView.clipsToBounds = YES;
        // Tint inside contentView instead of UIVisualEffectView.backgroundColor so blur compositing stays intact.
        UIView *scrim = [[UIView alloc] initWithFrame:self.glassView.contentView.bounds];
        scrim.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        scrim.backgroundColor = [UIColor colorWithRed:0.035 green:0.04 blue:0.055 alpha:0.42];
        scrim.userInteractionEnabled = NO;
        [self.glassView.contentView addSubview:scrim];
        [self addSubview:self.glassView];
    } else {
        self.backgroundColor = [UIColor colorWithRed:0.07 green:0.075 blue:0.085 alpha:0.97];
    }
}

- (void)buildScrollLayout {
    self.scrollView = [[KyoTokScrollView alloc] initWithFrame:self.bounds];
    self.scrollView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.scrollView.alwaysBounceVertical = YES;
    self.scrollView.showsVerticalScrollIndicator = NO;
    self.scrollView.delaysContentTouches = YES;
    self.scrollView.canCancelContentTouches = YES;
    self.scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentAlways;
    // Leave clean room for the top 38pt floating buttons below safe area.
    self.scrollView.contentInset = UIEdgeInsetsMake(54.0, 0.0, 28.0, 0.0);
    [self addSubview:self.scrollView];

    self.contentStack = [[UIStackView alloc] initWithFrame:CGRectZero];
    self.contentStack.axis = UILayoutConstraintAxisVertical;
    self.contentStack.spacing = 0.0;
    self.contentStack.alignment = UIStackViewAlignmentFill;
    self.contentStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scrollView addSubview:self.contentStack];

    self.contentWidthConstraint = [self.contentStack.widthAnchor constraintEqualToConstant:358.0];
    [NSLayoutConstraint activateConstraints:@[
        [self.contentStack.topAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.topAnchor],
        [self.contentStack.bottomAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.bottomAnchor],
        [self.contentStack.centerXAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.centerXAnchor],
        self.contentWidthConstraint,
    ]];
}

- (void)buildTopBarButtons {
    self.closeButton = [[KyoTokGlassCircleButton alloc] initWithSymbol:@"xmark" pointSize:15.0 label:KyoTokL(@"Закрыть", @"Close")];
    self.closeButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.closeButton addTarget:self action:@selector(handleCloseTap) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:self.closeButton];

    self.addButton = [[KyoTokGlassCircleButton alloc] initWithSymbol:@"plus" pointSize:16.0 label:KyoTokL(@"Быстрые настройки", @"Quick Settings")];
    self.addButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.addButton addTarget:self action:@selector(openQuickPicker) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:self.addButton];

    [NSLayoutConstraint activateConstraints:@[
        [self.closeButton.topAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.topAnchor constant:8.0],
        [self.closeButton.leadingAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.leadingAnchor constant:16.0],
        [self.closeButton.widthAnchor constraintEqualToConstant:38.0],
        [self.closeButton.heightAnchor constraintEqualToConstant:38.0],

        [self.addButton.topAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.topAnchor constant:8.0],
        [self.addButton.trailingAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.trailingAnchor constant:-16.0],
        [self.addButton.widthAnchor constraintEqualToConstant:38.0],
        [self.addButton.heightAnchor constraintEqualToConstant:38.0],
    ]];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (self.glassView) {
        self.glassView.frame = self.bounds;
    }
    CGFloat usableWidth = MIN(MAX(260.0, self.bounds.size.width - 32.0), 560.0);
    if (fabs(self.contentWidthConstraint.constant - usableWidth) > 0.5) {
        self.contentWidthConstraint.constant = usableWidth;
    }
}

- (void)handleCloseTap {
    if ([self.activeSectionID isEqualToString:@"tabbar_glass"]) {
        [self navigateToSectionID:@"appearance" animated:YES];
        return;
    }
    if (self.activeSectionID != nil) {
        [self navigateToSectionID:nil animated:YES];
        return;
    }
    [self setVisible:NO animated:YES];
}

- (void)updateTopBarForSectionAnimated:(BOOL)animated {
    BOOL inSection = (self.activeSectionID != nil);
    BOOL reduced = KyoTokReduceMotion();
    [self.closeButton setSymbol:(inSection ? @"chevron.left" : @"xmark")
                      pointSize:(inSection ? 16.0 : 15.0)
                          label:(inSection ? KyoTokL(@"Назад", @"Back") : KyoTokL(@"Закрыть", @"Close"))
                       animated:animated];
    if (inSection) {
        if (animated) {
            UIViewPropertyAnimator *anim =
                [[UIViewPropertyAnimator alloc] initWithDuration:(reduced ? 0.12 : 0.16)
                                                timingParameters:KyoTokEaseOutTiming()];
            [anim addAnimations:^{
                self.addButton.alpha = 0.0;
                if (!reduced) self.addButton.transform = CGAffineTransformMakeScale(0.86, 0.86);
            }];
            [anim addCompletion:^(UIViewAnimatingPosition pos) {
                if (self.activeSectionID != nil) {
                    self.addButton.hidden = YES;
                    self.addButton.transform = CGAffineTransformIdentity;
                }
            }];
            [anim startAnimation];
        } else {
            self.addButton.alpha = 0.0;
            self.addButton.hidden = YES;
            self.addButton.transform = CGAffineTransformIdentity;
        }
    } else {
        self.addButton.hidden = NO;
        if (animated) {
            if (!reduced) self.addButton.transform = CGAffineTransformMakeScale(0.86, 0.86);
            UIViewPropertyAnimator *anim =
                [[UIViewPropertyAnimator alloc] initWithDuration:0.0
                                                timingParameters:KyoTokSpringTiming(0.88, 0.22)];
            [anim addAnimations:^{
                self.addButton.alpha = 1.0;
                self.addButton.transform = CGAffineTransformIdentity;
            }];
            [anim startAnimation];
        } else {
            self.addButton.alpha = 1.0;
            self.addButton.transform = CGAffineTransformIdentity;
        }
    }
}

- (void)navigateToSectionID:(NSString *)sectionID animated:(BOOL)animated {
    BOOL poppingSub = ([self.activeSectionID isEqualToString:@"tabbar_glass"] &&
                       [sectionID isEqualToString:@"appearance"]);
    BOOL pushing = (sectionID != nil && !poppingSub);
    self.activeSectionID = sectionID;
    [self updateTopBarForSectionAnimated:animated];
    [self.bannerView setAnimating:(self.panelVisible && sectionID == nil)];

    if (!animated) {
        [self.scrollView setContentOffset:CGPointMake(0.0, -self.scrollView.adjustedContentInset.top) animated:NO];
        [self rebuildContent];
        return;
    }

    BOOL reduced = KyoTokReduceMotion();
    UIView *snapshot = [self.scrollView snapshotViewAfterScreenUpdates:NO];
    if (snapshot) {
        snapshot.frame = self.scrollView.frame;
        snapshot.userInteractionEnabled = NO;
        [self insertSubview:snapshot aboveSubview:self.scrollView];
    }

    [self.scrollView setContentOffset:CGPointMake(0.0, -self.scrollView.adjustedContentInset.top) animated:NO];
    [self rebuildContent];

    if (!reduced) {
        self.contentStack.alpha = 0.0;
        self.contentStack.transform = CGAffineTransformMakeTranslation(pushing ? 12.0 : -12.0, 0.0);
        UIViewPropertyAnimator *inAnim =
            [[UIViewPropertyAnimator alloc] initWithDuration:0.18
                                            timingParameters:KyoTokEaseOutTiming()];
        [inAnim addAnimations:^{
            self.contentStack.alpha = 1.0;
            self.contentStack.transform = CGAffineTransformIdentity;
        }];
        [inAnim startAnimation];
    }

    if (snapshot) {
        UIViewPropertyAnimator *outAnim =
            [[UIViewPropertyAnimator alloc] initWithDuration:0.15
                                            timingParameters:KyoTokEaseOutTiming()];
        [outAnim addAnimations:^{
            snapshot.alpha = 0.0;
            if (!reduced) {
                snapshot.transform = CGAffineTransformMakeTranslation(pushing ? -12.0 : 12.0, 0.0);
            }
        }];
        [outAnim addCompletion:^(UIViewAnimatingPosition pos) {
            [snapshot removeFromSuperview];
        }];
        [outAnim startAnimation];
    }
}


#pragma mark - Swipe-back gesture & Liquid Suite actions

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    if (gestureRecognizer != self.swipeBackPan) return YES;
    if (!self.panelVisible || self.activeSectionID == nil) return NO;
    for (UIView *sub in self.subviews) {
        if ([sub isKindOfClass:[KyoTokModalPicker class]]) return NO;
    }
    UIView *v = touch.view;
    while (v && v != self) {
        if ([v isKindOfClass:[UISlider class]] ||
            [v isKindOfClass:[UISwitch class]] ||
            [v isKindOfClass:[KyoTokTabGlassPreviewView class]] ||
            [v isKindOfClass:[KyoTokBannerView class]]) {
            return NO;
        }
        v = v.superview;
    }
    return YES;
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if (gestureRecognizer != self.swipeBackPan) return YES;
    if (!self.panelVisible || self.activeSectionID == nil) return NO;
    CGPoint vel = [self.swipeBackPan velocityInView:self];
    return vel.x > 0.0 && fabs(vel.x) > fabs(vel.y) * 1.15;
}

- (void)handleSwipeBackPan:(UIPanGestureRecognizer *)gr {
    if (!self.panelVisible || self.activeSectionID == nil) return;
    CGFloat tx = MAX(0.0, [gr translationInView:self].x);
    if (gr.state == UIGestureRecognizerStateBegan || gr.state == UIGestureRecognizerStateChanged) {
        if (!KyoTokReduceMotion()) {
            self.contentStack.transform = CGAffineTransformMakeTranslation(tx, 0.0);
        }
        self.contentStack.alpha = 1.0 - MIN(0.32, tx / 420.0);
        return;
    }
    CGFloat vx = [gr velocityInView:self].x;
    BOOL shouldPop = (gr.state == UIGestureRecognizerStateEnded) && (tx > 86.0 || vx > 420.0);
    if (shouldPop) {
        UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
        [h impactOccurred];
        NSString *target = [self.activeSectionID isEqualToString:@"tabbar_glass"] ? @"appearance" : nil;
        self.contentStack.transform = CGAffineTransformIdentity;
        self.contentStack.alpha = 1.0;
        [self navigateToSectionID:target animated:YES];
        return;
    }
    if (KyoTokReduceMotion()) {
        self.contentStack.transform = CGAffineTransformIdentity;
        self.contentStack.alpha = 1.0;
        return;
    }
    UIViewPropertyAnimator *anim =
        [[UIViewPropertyAnimator alloc] initWithDuration:0.0
                                        timingParameters:KyoTokSpringTiming(0.86, 0.24)];
    [anim addAnimations:^{
        self.contentStack.transform = CGAffineTransformIdentity;
        self.contentStack.alpha = 1.0;
    }];
    [anim startAnimation];
}

- (void)handleLiquidSuiteExpandTap {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h impactOccurred];
    BOOL nextExpanded = ![KyoTokSettings isLiquidSuiteExpanded];
    [KyoTokSettings setLiquidSuiteExpanded:nextExpanded];
    if (KyoTokReduceMotion()) {
        [self rebuildContent];
        return;
    }
    [UIView transitionWithView:self.contentStack
                      duration:0.22
                       options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction
                    animations:^{
        [self rebuildContent];
    } completion:nil];
}

- (void)handleLiquidSuiteMasterChanged:(UISwitch *)sender {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [h impactOccurred];
    BOOL nextOn = sender.isOn;
    if (KyoTokReduceMotion() || ![self.activeSectionID isEqualToString:@"experimental"]) {
        [KyoTokSettings setBool:nextOn forKey:@"lg_tiktok_master"];
        return;
    }
    [UIView transitionWithView:self.contentStack
                      duration:0.20
                       options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction
                    animations:^{
        [KyoTokSettings setBool:nextOn forKey:@"lg_tiktok_master"];
    } completion:nil];
}


- (void)openTabGlassConfigurator {
    [self navigateToSectionID:@"tabbar_glass" animated:YES];
}


#pragma mark - Tab Glass configurator actions

- (void)handleTabGlassEnableTap {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h impactOccurred];
    [KyoTokSettings setBool:YES forKey:@"liquid_glass_tabbar"];
}

- (void)handleTabGlassStyleTap:(UIButton *)sender {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h impactOccurred];
    [KyoTokSettings setTabGlassStyle:(sender.tag == 1 ? @"clear" : @"regular")];
}

- (void)handleTabGlassThemeTap:(UIButton *)sender {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h impactOccurred];
    NSString *theme = sender.tag == 1 ? @"dark" : (sender.tag == 2 ? @"light" : @"auto");
    [KyoTokSettings setTabGlassTheme:theme];
}

- (void)handleTabGlassAutoFitChanged:(UISwitch *)sender {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h impactOccurred];
    [KyoTokSettings setTabGlassAutoFit:sender.isOn];
}

- (void)handleTabGlassShadowChanged:(UISwitch *)sender {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h impactOccurred];
    [KyoTokSettings setTabGlassShadowEnabled:sender.isOn];
}

- (void)handleTabGlassRadiusChanged:(UISlider *)sender {
    double val = (sender.value <= 15.5f) ? 0.0 : round(sender.value);
    self.radiusValueLabel.text = (val <= 0.5) ? KyoTokL(@"Авто", @"Auto") : [NSString stringWithFormat:@"%.0f pt", val];
    [KyoTokSettings setTabGlassRadius:val];
}

- (void)handleTabGlassPillChanged:(UISwitch *)sender {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h impactOccurred];
    [KyoTokSettings setTabGlassPillEnabled:sender.isOn];
}

- (void)handleTabGlassPillAlphaChanged:(UISlider *)sender {
    self.pillAlphaValueLabel.text = [NSString stringWithFormat:@"%.0f%%", sender.value * 100.0];
    [KyoTokSettings setTabGlassPillAlpha:sender.value];
}

- (void)handleTabGlassTintTap:(UIButton *)sender {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h impactOccurred];
    if (sender.tag == 100) {
        [KyoTokSettings setTabGlassTintID:@"none"];
        return;
    }
    NSArray<KyoTokAccentOption *> *accents = [KyoTokSettings allAccents];
    if (sender.tag >= 0 && sender.tag < (NSInteger)accents.count) {
        [KyoTokSettings setTabGlassTintID:accents[(NSUInteger)sender.tag].identifier];
        if ([KyoTokSettings tabGlassTintAlpha] < 0.01) {
            [KyoTokSettings setTabGlassTintAlpha:0.18];
        }
    }
}

- (void)handleTabGlassTintAlphaChanged:(UISlider *)sender {
    self.tintAlphaValueLabel.text = [NSString stringWithFormat:@"%.0f%%", sender.value * 100.0];
    [KyoTokSettings setTabGlassTintAlpha:sender.value];
}

- (void)handleTabGlassResetTap {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [h impactOccurred];
    [KyoTokSettings resetTabGlassSettings];
    [KyoTokGlassPanel showToast:KyoTokL(@"Стиль дока сброшен", @"Dock style reset")];
}


#pragma mark - Actions

- (void)handleSectionRowTap:(KyoTokNavRow *)sender {
    if (sender.accessibilityIdentifier.length > 0) {
        [self navigateToSectionID:sender.accessibilityIdentifier animated:YES];
    }
}

- (void)handleSpeedChipTap:(UIButton *)sender {
    NSArray<NSNumber *> *rates = @[ @1.0, @1.25, @1.5, @2.0 ];
    if (sender.tag < 0 || sender.tag >= (NSInteger)rates.count) return;
    double rate = rates[(NSUInteger)sender.tag].doubleValue;
    if (![KyoTokSettings boolForKey:@"remember_speed"] && fabs(rate - 1.0) > 0.01) {
        [KyoTokSettings setBool:YES forKey:@"remember_speed"];
    }
    [KyoTokSettings setSavedPlaybackRate:rate];
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic impactOccurred];
    if ([self.activeSectionID isEqualToString:@"player"]) {
        [self rebuildContent];
    }
}

- (void)handleHoldSpeedChipTap:(UIButton *)sender {
    NSArray<NSNumber *> *rates = @[ @1.5, @2.0, @2.5, @3.0 ];
    if (sender.tag < 0 || sender.tag >= (NSInteger)rates.count) return;
    double rate = rates[(NSUInteger)sender.tag].doubleValue;
    if (![KyoTokSettings boolForKey:@"hold_speed_enabled"]) {
        [KyoTokSettings setBool:YES forKey:@"hold_speed_enabled"];
    }
    [KyoTokSettings setHoldPlaybackRate:rate];
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic impactOccurred];
    if ([self.activeSectionID isEqualToString:@"player"]) {
        [self rebuildContent];
    }
}

- (void)handleEditFeedStopWordsTap {
    UIViewController *presenter = self.window.rootViewController;
    while (presenter.presentedViewController && !presenter.presentedViewController.isBeingDismissed) {
        presenter = presenter.presentedViewController;
    }
    if (!presenter || [presenter isKindOfClass:[UIAlertController class]]) return;

    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:KyoTokL(@"Стоп-слова и хештеги", @"Stop-Words & Hashtags")
                                            message:KyoTokL(@"Через запятую (без учёта регистра). Например: #реклама, кринж, casino",
                                                            @"Comma-separated (case-insensitive). Example: #ad, crypto, giveaway")
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.text = [KyoTokSettings feedStopWords];
        tf.placeholder = KyoTokL(@"#реклама, спонсор", @"#ad, sponsored");
        tf.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Отмена", @"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Очистить", @"Clear") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        [KyoTokSettings setFeedStopWords:@""];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Сохранить", @"Save") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *val = alert.textFields.firstObject.text ?: @"";
        if (val.length > 0 && ![KyoTokSettings boolForKey:@"feed_filters"]) {
            [KyoTokSettings setBool:YES forKey:@"feed_filters"];
        }
        [KyoTokSettings setFeedStopWords:val];
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)handleFeedMaxDurationChipTap:(UIButton *)sender {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h impactOccurred];
    NSArray<NSNumber *> *presets = @[ @0, @15, @30, @60, @180 ];
    if (sender.tag >= 0 && sender.tag < (NSInteger)presets.count) {
        NSInteger sec = presets[(NSUInteger)sender.tag].integerValue;
        if (sec > 0 && ![KyoTokSettings boolForKey:@"feed_filters"]) {
            [KyoTokSettings setBool:YES forKey:@"feed_filters"];
        }
        [KyoTokSettings setFeedMaxDurationSec:sec];
        return;
    }
    UIViewController *presenter = self.window.rootViewController;
    while (presenter.presentedViewController && !presenter.presentedViewController.isBeingDismissed) {
        presenter = presenter.presentedViewController;
    }
    if (!presenter || [presenter isKindOfClass:[UIAlertController class]]) return;

    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:KyoTokL(@"Макс. длительность видео (сек)", @"Max Video Duration (sec)")
                                            message:KyoTokL(@"0 = без ограничения (до 3600 сек)", @"0 = no limit (up to 3600 sec)")
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.keyboardType = UIKeyboardTypeNumberPad;
        tf.text = [NSString stringWithFormat:@"%ld", (long)[KyoTokSettings feedMaxDurationSec]];
        tf.placeholder = @"60";
    }];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Отмена", @"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Применить", @"Apply") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSInteger val = MAX(0, MIN(3600, alert.textFields.firstObject.text.integerValue));
        if (val > 0 && ![KyoTokSettings boolForKey:@"feed_filters"]) {
            [KyoTokSettings setBool:YES forKey:@"feed_filters"];
        }
        [KyoTokSettings setFeedMaxDurationSec:val];
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)handleHideSlideshowsChanged:(UISwitch *)sender {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h impactOccurred];
    if (sender.isOn && ![KyoTokSettings boolForKey:@"feed_filters"]) {
        [KyoTokSettings setBool:YES forKey:@"feed_filters"];
    }
    [KyoTokSettings setBool:sender.isOn forKey:@"hide_slideshows"];
}

- (void)openRegionPicker:(UIView *)sender {
    __weak typeof(self) weakSelf = self;
    [KyoTokRegionPicker presentInView:self
                           fromSource:sender
                         selectedCode:[KyoTokSettings selectedRegionCode]
                             onSelect:^(NSString *code) {
        [KyoTokSettings setSelectedRegionCode:code];
        KyoTokGlassPanel *strongSelf = weakSelf;
        if (strongSelf && [strongSelf.activeSectionID isEqualToString:@"privacy"]) {
            [strongSelf rebuildContent];
        }
        os_log(OS_LOG_DEFAULT, "KyoTok region = %{public}@", code.length ? code : @"default");
    }];
}

- (void)openStreakStickerPicker:(UIView *)sender {
    __weak typeof(self) weakSelf = self;
    [KyoTokStreakStickerPicker presentInView:self
                                  fromSource:sender
                                    onChange:^{
        KyoTokGlassPanel *strongSelf = weakSelf;
        if (strongSelf && [strongSelf.activeSectionID isEqualToString:@"privacy"]) {
            [strongSelf rebuildContent];
        }
    }];
}

- (void)handleRenewStreaksNowTap {
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [haptic impactOccurred];
    KyoTokRenewStreaksNow(YES);
}

- (void)handleVisualStreakDaysTap:(UIButton *)sender {
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic impactOccurred];
    NSArray<NSNumber *> *presets = @[ @7, @30, @100, @365, @999 ];
    if (sender.tag >= 0 && sender.tag < (NSInteger)presets.count) {
        NSInteger days = presets[(NSUInteger)sender.tag].integerValue;
        if (![KyoTokSettings boolForKey:@"visual_streaks"]) {
            [KyoTokSettings setBool:YES forKey:@"visual_streaks"];
        }
        [KyoTokSettings setVisualStreakDays:days];
        return;
    }
    UIViewController *presenter = self.window.rootViewController;
    while (presenter.presentedViewController && !presenter.presentedViewController.isBeingDismissed) {
        presenter = presenter.presentedViewController;
    }
    if (!presenter || [presenter isKindOfClass:[UIAlertController class]]) return;
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:KyoTokL(@"Число дней на огоньках", @"Visual Streak Days")
                                            message:KyoTokL(@"Показывается только локально на твоём устройстве (1–99999).",
                                                            @"Displayed locally on your device only (1–99999).")
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.keyboardType = UIKeyboardTypeNumberPad;
        tf.text = [NSString stringWithFormat:@"%ld", (long)[KyoTokSettings visualStreakDays]];
        tf.placeholder = @"100";
    }];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Отмена", @"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Применить", @"Apply") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSInteger val = alert.textFields.firstObject.text.integerValue;
        if (val < 1) val = 1;
        if (val > 99999) val = 99999;
        if (![KyoTokSettings boolForKey:@"visual_streaks"]) {
            [KyoTokSettings setBool:YES forKey:@"visual_streaks"];
        }
        [KyoTokSettings setVisualStreakDays:val];
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)handleVisualStreakModeTap:(UIButton *)sender {
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic impactOccurred];
    NSString *mode = (sender.tag == 1) ? @"existing" : @"all";
    if (![KyoTokSettings boolForKey:@"visual_streaks"]) {
        [KyoTokSettings setBool:YES forKey:@"visual_streaks"];
    }
    [KyoTokSettings setVisualStreakMode:mode];
}

- (void)handleNickGradientTileTap:(UIControl *)sender {
    NSArray<KyoTokNickGradientOption *> *presets = [KyoTokSettings allNickGradients];
    if (sender.tag < 0 || sender.tag >= (NSInteger)presets.count) return;
    KyoTokNickGradientOption *chosen = presets[(NSUInteger)sender.tag];
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic impactOccurred];
    if (![KyoTokSettings boolForKey:@"nick_gradient"]) {
        [KyoTokSettings setBool:YES forKey:@"nick_gradient"];
    }
    [KyoTokSettings setSelectedNickGradientID:chosen.identifier];
    os_log(OS_LOG_DEFAULT, "KyoTok nick gradient = %{public}@", chosen.identifier);
}

- (void)handleNickGradientScopeTap:(UIButton *)sender {
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic impactOccurred];
    NSString *scope = (sender.tag == 1) ? @"mine" : @"all";
    if (![KyoTokSettings boolForKey:@"nick_gradient"]) {
        [KyoTokSettings setBool:YES forKey:@"nick_gradient"];
    }
    [KyoTokSettings setNickGradientScope:scope];
}

- (void)handleCustomNickGradientTap {
    UIViewController *presenter = self.window.rootViewController;
    if (!presenter || presenter.presentedViewController) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:KyoTokTr(@"Свои цвета")
                                                                   message:KyoTokTr(@"Введите два или три цвета в формате #RRGGBB")
                                                            preferredStyle:UIAlertControllerStyleAlert];
    NSArray<NSString *> *colors = [KyoTokSettings customNickGradientHexColors];
    for (NSUInteger i = 0; i < 3; i++) {
        [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.text = i < colors.count ? colors[i] : nil;
            field.placeholder = i < 2 ? @"#RRGGBB" : KyoTokTr(@"Третий цвет (необязательно)");
            field.keyboardType = UIKeyboardTypeASCIICapable;
            field.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
            field.autocorrectionType = UITextAutocorrectionTypeNo;
            field.spellCheckingType = UITextSpellCheckingTypeNo;
        }];
    }
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokTr(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Применить", @"Apply")
                                             style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        NSArray<UITextField *> *fields = weakAlert.textFields;
        if (fields.count != 3) return;
        NSMutableArray *values = [NSMutableArray arrayWithArray:@[ fields[0].text ?: @"", fields[1].text ?: @"" ]];
        NSString *third = [fields[2].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (third.length) [values addObject:third];
        if (![KyoTokSettings setCustomNickGradientHexColors:values]) {
            [KyoTokGlassPanel showToast:KyoTokTr(@"Проверьте HEX-коды цветов")];
            return;
        }
        if (![KyoTokSettings boolForKey:@"nick_gradient"]) [KyoTokSettings setBool:YES forKey:@"nick_gradient"];
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)handleProfileEffectTileTap:(UIControl *)sender {
    NSArray<KyoTokProfileEffectOption *> *effects = [KyoTokSettings allProfileEffects];
    if (sender.tag < 0 || sender.tag >= (NSInteger)effects.count) return;
    KyoTokProfileEffectOption *chosen = effects[(NSUInteger)sender.tag];
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic impactOccurred];
    [KyoTokSettings setSelectedProfileEffectID:chosen.identifier];
    os_log(OS_LOG_DEFAULT, "KyoTok profile effect = %{public}@", chosen.identifier);
}

- (void)handleMarkAllReadTap {
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [haptic impactOccurred];
    KyoTokMarkAllChatsAsRead();
}

- (void)handleAvatarShapeTap:(UIControl *)sender {
    NSArray<KyoTokAvatarShapeOption *> *shapes = [KyoTokSettings allAvatarShapes];
    if (sender.tag < 0 || sender.tag >= (NSInteger)shapes.count) return;
    KyoTokAvatarShapeOption *chosen = shapes[(NSUInteger)sender.tag];
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic impactOccurred];
    [KyoTokSettings setSelectedAvatarShapeID:chosen.identifier];
    [KyoTokGlassPanel showToast:[NSString stringWithFormat:KyoTokL(@"Аватарки: %@", @"Avatars: %@"), chosen.name]];
    os_log(OS_LOG_DEFAULT, "KyoTok avatar shape = %{public}@", chosen.identifier);
}

- (void)handleAppIconTileTap:(UIControl *)sender {
    NSArray<KyoTokAppIconOption *> *icons = [KyoTokSettings allAppIcons];
    if (sender.tag < 0 || sender.tag >= (NSInteger)icons.count) return;
    KyoTokAppIconOption *chosen = icons[(NSUInteger)sender.tag];

    UIApplication *app = UIApplication.sharedApplication;
    if (!app.supportsAlternateIcons) {
        UINotificationFeedbackGenerator *err = [[UINotificationFeedbackGenerator alloc] init];
        [err notificationOccurred:UINotificationFeedbackTypeError];
        [KyoTokGlassPanel showToast:KyoTokL(@"Смена иконки недоступна", @"Alternate icons unavailable")];
        return;
    }

    NSString *currentName = app.alternateIconName;
    BOOL iconMatchesSystem = (chosen.bundleIconName == nil && currentName == nil) ||
                             (chosen.bundleIconName != nil && [chosen.bundleIconName isEqualToString:currentName]);
    BOOL alreadyActive = [chosen.identifier isEqualToString:[KyoTokSettings selectedAppIconID]] && iconMatchesSystem;
    if (alreadyActive) {
        UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleSoft];
        [haptic impactOccurred];
        return;
    }

    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic impactOccurred];

    [app setAlternateIconName:chosen.bundleIconName completionHandler:^(NSError * _Nullable error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error) {
                UINotificationFeedbackGenerator *fb = [[UINotificationFeedbackGenerator alloc] init];
                [fb notificationOccurred:UINotificationFeedbackTypeError];
                os_log_error(OS_LOG_DEFAULT, "KyoTok setAlternateIconName(%{public}@) failed: %{public}@",
                             chosen.bundleIconName ?: @"primary", error.localizedDescription);
                [KyoTokGlassPanel showToast:[NSString stringWithFormat:KyoTokL(@"Ошибка: %@", @"Error: %@"), error.localizedDescription]];
                return;
            }
            UINotificationFeedbackGenerator *fb = [[UINotificationFeedbackGenerator alloc] init];
            [fb notificationOccurred:UINotificationFeedbackTypeSuccess];
            [KyoTokSettings setSelectedAppIconID:chosen.identifier];
            [KyoTokGlassPanel showToast:[NSString stringWithFormat:KyoTokL(@"Иконка: %@", @"Icon: %@"), chosen.name]];
            os_log(OS_LOG_DEFAULT, "KyoTok app icon = %{public}@ (system=%{public}@)",
                   chosen.identifier, UIApplication.sharedApplication.alternateIconName ?: @"primary");
        });
    }];
}

- (void)handlePetTileTap:(UIControl *)sender {
    NSArray<KyoTokPetOption *> *pets = [KyoTokSettings allPets];
    if (sender.tag < 0 || sender.tag >= (NSInteger)pets.count) return;
    KyoTokPetOption *chosen = pets[(NSUInteger)sender.tag];
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic impactOccurred];
    if (![KyoTokSettings boolForKey:@"pet_enabled"]) {
        [KyoTokSettings setBool:YES forKey:@"pet_enabled"];
    }
    [KyoTokSettings setSelectedPetID:chosen.identifier];
    [KyoTokGlassPanel showToast:[NSString stringWithFormat:KyoTokL(@"Питомец: %@", @"Pet: %@"), chosen.name]];
    os_log(OS_LOG_DEFAULT, "KyoTok pet = %{public}@", chosen.identifier);
}

- (void)handleAccentSwatchTap:(UIButton *)sender {
    NSArray<KyoTokAccentOption *> *accents = [KyoTokSettings allAccents];
    if (sender.tag < 0 || sender.tag >= (NSInteger)accents.count) return;
    KyoTokAccentOption *chosen = accents[(NSUInteger)sender.tag];
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic impactOccurred];
    [KyoTokSettings setSelectedAccentID:chosen.identifier];
    os_log(OS_LOG_DEFAULT, "KyoTok accent = %{public}@", chosen.identifier);
}

- (void)handleLanguageSegmentTap:(UIButton *)sender {
    NSString *target = @[ @"auto", @"en", @"ru" ][sender.tag];
    NSString *current = [KyoTokSettings languageOverride] ?: @"auto";
    if ([current isEqualToString:target]) return;
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic impactOccurred];
    [KyoTokSettings setLanguageCode:target];
    [self rebuildContent];
    NSString *message = sender.tag == 0 ? KyoTokL(@"Язык определяется автоматически", @"Language follows your device or TikTok")
        : KyoTokL(@"Выбран русский язык", @"English selected");
    [KyoTokGlassPanel showToast:message];
}

- (void)handleShowOnboardingTap {
    if (!KyoTokSharedOverlayWindow) return;
    UIView *hostView = KyoTokSharedOverlayWindow.rootViewController.view;
    if (!hostView) return;
    [self setVisible:NO animated:YES];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.24 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [KyoTokOnboardingView presentInView:hostView onComplete:^{
            KyoTokGlassPanel *p = [KyoTokGlassPanel installedPanel];
            [p rebuildContent];
        }];
    });
}

- (void)handleResetTap {
    UIViewController *presenter = self.window.rootViewController;
    if (!presenter) {
        [KyoTokSettings resetAll];
        return;
    }
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:KyoTokL(@"Сбросить настройки KyoTok?", @"Reset KyoTok settings?")
                                            message:KyoTokL(@"Все переключатели и быстрые настройки вернутся к исходным значениям.",
                                                            @"All toggles and quick settings will return to their defaults.")
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Отмена", @"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Сбросить", @"Reset")
                                              style:UIAlertActionStyleDestructive
                                            handler:^(UIAlertAction *action) {
        [KyoTokSettings resetAll];
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)openQuickPicker {
    __weak typeof(self) weakSelf = self;
    [KyoTokQuickPicker presentInView:self
                          fromSource:self.addButton
                         selectedIDs:[KyoTokSettings quickSettingIDs]
                            onChange:^(NSArray<NSString *> *updatedIDs) {
        KyoTokGlassPanel *strongSelf = weakSelf;
        if (!strongSelf) return;
        [KyoTokSettings setQuickSettingIDs:updatedIDs];
        if (strongSelf.activeSectionID == nil) {
            [strongSelf rebuildContent];
        }
        os_log(OS_LOG_DEFAULT, "KyoTok quick settings count = %lu", (unsigned long)updatedIDs.count);
    }];
}

@end
