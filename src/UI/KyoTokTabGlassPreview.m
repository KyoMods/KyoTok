#import "KyoTokUIPrivate.h"

#pragma mark - Live realistic TikTok Liquid Glass preview

@interface KyoTokTabGlassPreviewView ()
@property (nonatomic, strong) CAGradientLayer *sceneGradient;
@property (nonatomic, strong) UIView *orbA;
@property (nonatomic, strong) UIView *orbB;
@property (nonatomic, strong) UILabel *mockAuthor;
@property (nonatomic, strong) UILabel *mockCaption;
@property (nonatomic, strong) UIStackView *rightRailStack;
@property (nonatomic, strong) UIView *railAvatarDot;
@property (nonatomic, strong) NSMutableArray<UIImageView *> *railIcons;
@property (nonatomic, strong) KyoTokSpringButton *backdropToggleBtn;
@property (nonatomic, assign) BOOL lightBackdrop;
@property (nonatomic, strong) UIView *scrubberTrack;
@property (nonatomic, strong) UIView *scrubberFill;
@property (nonatomic, strong) UIView *scrubberThumb;
@property (nonatomic, strong) UIView *homeIndicator;
@property (nonatomic, strong) UIView *shadowHost;
@property (nonatomic, strong) UIVisualEffectView *glassView;
@property (nonatomic, strong) UIView *tintView;
@property (nonatomic, strong) UIView *pillView;
@property (nonatomic, strong) NSMutableArray<UIControl *> *tabButtons;
@property (nonatomic, strong) NSMutableArray<UIImageView *> *tabIcons;
@property (nonatomic, strong) NSMutableArray<UILabel *> *tabLabels;
@property (nonatomic, strong) UIView *plusContainer;
@property (nonatomic, strong) UIPanGestureRecognizer *pillPanGesture;
@property (nonatomic, strong) UIViewPropertyAnimator *pillAnimator;
@property (nonatomic, assign) BOOL isDraggingPill;
@property (nonatomic, assign) NSInteger dragHoverIndex;
@property (nonatomic, copy) NSString *appliedEffectKey;
@property (nonatomic, assign) BOOL appliedUsedNativeTint;
@property (nonatomic, assign) NSInteger selectedTabIndex;
- (void)refreshAnimated:(BOOL)animated;
@end

@implementation KyoTokTabGlassPreviewView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.cornerRadius = 22.0;
    self.layer.borderWidth = 0.5;
    self.layer.borderColor = KyoTokCardBorderColor().CGColor;
    self.clipsToBounds = YES;
    _selectedTabIndex = 0;
    _dragHoverIndex = -1;
    _tabButtons = [NSMutableArray array];
    _tabIcons = [NSMutableArray array];
    _tabLabels = [NSMutableArray array];
    _railIcons = [NSMutableArray array];

    // Simulated video backdrop inside the preview frame so UIGlassEffect bends real contrast & hue.
    _sceneGradient = [CAGradientLayer layer];
    _sceneGradient.startPoint = CGPointMake(0.0, 0.0);
    _sceneGradient.endPoint = CGPointMake(1.0, 1.0);
    _sceneGradient.colors = @[
        (id)[UIColor colorWithRed:0.09 green:0.16 blue:0.28 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.26 green:0.17 blue:0.32 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.64 green:0.32 blue:0.24 alpha:1.0].CGColor,
    ];
    _sceneGradient.locations = @[ @0.0, @0.52, @1.0 ];
    [self.layer addSublayer:_sceneGradient];

    _orbA = [[UIView alloc] initWithFrame:CGRectZero];
    _orbA.backgroundColor = [UIColor colorWithRed:0.96 green:0.72 blue:0.56 alpha:0.36];
    _orbA.userInteractionEnabled = NO;
    [self addSubview:_orbA];

    _orbB = [[UIView alloc] initWithFrame:CGRectZero];
    _orbB.backgroundColor = [UIColor colorWithRed:0.24 green:0.84 blue:0.86 alpha:0.30];
    _orbB.userInteractionEnabled = NO;
    [self addSubview:_orbB];

    // Miniature TikTok feed metadata + right rail + scrubber sitting cleanly ABOVE the floating capsule.
    _mockAuthor = [[UILabel alloc] initWithFrame:CGRectZero];
    _mockAuthor.text = @"@kyotok.demo";
    _mockAuthor.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightSemibold];
    _mockAuthor.textColor = [UIColor colorWithWhite:1.0 alpha:0.92];
    _mockAuthor.userInteractionEnabled = NO;
    [self addSubview:_mockAuthor];

    _mockCaption = [[UILabel alloc] initWithFrame:CGRectZero];
    _mockCaption.text = KyoTokL(@"#liquidglass · потяни пилюлю", @"#liquidglass · drag the pill");
    _mockCaption.font = [UIFont systemFontOfSize:10.5 weight:UIFontWeightRegular];
    _mockCaption.textColor = [UIColor colorWithWhite:1.0 alpha:0.72];
    _mockCaption.userInteractionEnabled = NO;
    [self addSubview:_mockCaption];

    _rightRailStack = [[UIStackView alloc] initWithFrame:CGRectZero];
    _rightRailStack.axis = UILayoutConstraintAxisVertical;
    _rightRailStack.alignment = UIStackViewAlignmentCenter;
    _rightRailStack.spacing = 6.0;
    _rightRailStack.userInteractionEnabled = NO;

    _railAvatarDot = [[UIView alloc] initWithFrame:CGRectMake(0.0, 0.0, 18.0, 18.0)];
    _railAvatarDot.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.34];
    _railAvatarDot.layer.cornerRadius = 9.0;
    _railAvatarDot.layer.borderWidth = 1.0;
    _railAvatarDot.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.78].CGColor;
    [_railAvatarDot.widthAnchor constraintEqualToConstant:18.0].active = YES;
    [_railAvatarDot.heightAnchor constraintEqualToConstant:18.0].active = YES;
    [_rightRailStack addArrangedSubview:_railAvatarDot];

    UIImageSymbolConfiguration *railCfg =
        [UIImageSymbolConfiguration configurationWithPointSize:11.5 weight:UIImageSymbolWeightSemibold];
    for (NSString *sym in @[ @"heart.fill", @"bubble.right.fill", @"arrowshape.turn.up.right.fill" ]) {
        UIImageView *iv = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:sym withConfiguration:railCfg]];
        iv.contentMode = UIViewContentModeScaleAspectFit;
        iv.tintColor = [UIColor colorWithWhite:1.0 alpha:0.80];
        [iv.widthAnchor constraintEqualToConstant:15.0].active = YES;
        [iv.heightAnchor constraintEqualToConstant:15.0].active = YES;
        [_railIcons addObject:iv];
        [_rightRailStack addArrangedSubview:iv];
    }
    [self addSubview:_rightRailStack];

    _backdropToggleBtn = [KyoTokSpringButton buttonWithType:UIButtonTypeCustom];
    _backdropToggleBtn.layer.cornerCurve = kCACornerCurveContinuous;
    _backdropToggleBtn.layer.cornerRadius = 13.0;
    _backdropToggleBtn.layer.borderWidth = 0.5;
    _backdropToggleBtn.accessibilityLabel = KyoTokL(@"Сменить фон превью", @"Toggle preview backdrop");
    [_backdropToggleBtn addTarget:self action:@selector(handleBackdropToggleTap) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_backdropToggleBtn];

    _scrubberTrack = [[UIView alloc] initWithFrame:CGRectZero];
    _scrubberTrack.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.28];
    _scrubberTrack.layer.cornerRadius = 1.0;
    _scrubberTrack.userInteractionEnabled = NO;
    [self addSubview:_scrubberTrack];

    _scrubberFill = [[UIView alloc] initWithFrame:CGRectZero];
    _scrubberFill.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.92];
    _scrubberFill.layer.cornerRadius = 1.0;
    _scrubberFill.userInteractionEnabled = NO;
    [self addSubview:_scrubberFill];

    _scrubberThumb = [[UIView alloc] initWithFrame:CGRectZero];
    _scrubberThumb.backgroundColor = [UIColor whiteColor];
    _scrubberThumb.layer.cornerRadius = 3.0;
    _scrubberThumb.userInteractionEnabled = NO;
    [self addSubview:_scrubberThumb];

    _homeIndicator = [[UIView alloc] initWithFrame:CGRectZero];
    _homeIndicator.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.86];
    _homeIndicator.layer.cornerRadius = 2.0;
    _homeIndicator.userInteractionEnabled = NO;
    [self addSubview:_homeIndicator];

    _shadowHost = [[UIView alloc] initWithFrame:CGRectZero];
    _shadowHost.backgroundColor = [UIColor clearColor];
    _shadowHost.userInteractionEnabled = NO;
    _shadowHost.layer.shadowColor = [UIColor blackColor].CGColor;
    _shadowHost.layer.shadowOpacity = 0.30;
    _shadowHost.layer.shadowRadius = 14.0;
    _shadowHost.layer.shadowOffset = CGSizeMake(0.0, 5.0);
    [self addSubview:_shadowHost];

    _glassView = [[UIVisualEffectView alloc] initWithEffect:nil];
    _glassView.userInteractionEnabled = NO;
    _glassView.layer.cornerCurve = kCACornerCurveContinuous;
    _glassView.clipsToBounds = YES;
    [self addSubview:_glassView];

    _tintView = [[UIView alloc] initWithFrame:CGRectZero];
    _tintView.userInteractionEnabled = NO;
    [_glassView.contentView addSubview:_tintView];

    _pillView = [[UIView alloc] initWithFrame:CGRectZero];
    _pillView.userInteractionEnabled = NO;
    _pillView.layer.cornerCurve = kCACornerCurveContinuous;
    _pillView.layer.borderWidth = 0.5;
    [_glassView.contentView addSubview:_pillView];

    NSArray<NSString *> *titles = [KyoTokSettings isRussianLanguage]
        ? @[ @"Главная", @"Друзья", @"", @"Входящие", @"Профиль" ]
        : @[ @"Home", @"Friends", @"", @"Inbox", @"Profile" ];
    NSArray<NSString *> *symbols = @[ @"house.fill", @"person.crop.circle.fill", @"", @"ellipsis.message", @"person" ];
    UIImageSymbolConfiguration *symCfg =
        [UIImageSymbolConfiguration configurationWithPointSize:16.5 weight:UIImageSymbolWeightMedium];

    for (NSUInteger i = 0; i < titles.count; i++) {
        UIControl *btn = [[UIControl alloc] initWithFrame:CGRectZero];
        btn.tag = (NSInteger)i;
        btn.accessibilityLabel = titles[i].length ? titles[i] : KyoTokL(@"Создать", @"Create");
        [btn addTarget:self action:@selector(handlePreviewTabTap:) forControlEvents:UIControlEventTouchUpInside];

        if (i == 2) {
            // Authentic TikTok cyan / pink layered "+" pill button.
            UIView *plusWrap = [[UIView alloc] initWithFrame:CGRectMake(0.0, 0.0, 38.0, 26.0)];
            plusWrap.userInteractionEnabled = NO;

            UIView *cyan = [[UIView alloc] initWithFrame:CGRectMake(0.0, 0.0, 32.0, 26.0)];
            cyan.backgroundColor = [UIColor colorWithRed:0.145 green:0.957 blue:0.933 alpha:1.0];
            cyan.layer.cornerRadius = 8.0;
            cyan.layer.cornerCurve = kCACornerCurveContinuous;
            [plusWrap addSubview:cyan];

            UIView *pink = [[UIView alloc] initWithFrame:CGRectMake(6.0, 0.0, 32.0, 26.0)];
            pink.backgroundColor = [UIColor colorWithRed:0.996 green:0.173 blue:0.333 alpha:1.0];
            pink.layer.cornerRadius = 8.0;
            pink.layer.cornerCurve = kCACornerCurveContinuous;
            [plusWrap addSubview:pink];

            UIView *centerPill = [[UIView alloc] initWithFrame:CGRectMake(3.0, 0.0, 32.0, 26.0)];
            centerPill.backgroundColor = [UIColor whiteColor];
            centerPill.layer.cornerRadius = 8.0;
            centerPill.layer.cornerCurve = kCACornerCurveContinuous;
            [plusWrap addSubview:centerPill];

            UIImageSymbolConfiguration *plusCfg =
                [UIImageSymbolConfiguration configurationWithPointSize:13.5 weight:UIImageSymbolWeightBold];
            UIImageView *plusImg = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"plus"
                                                                             withConfiguration:plusCfg]];
            plusImg.tintColor = [UIColor colorWithWhite:0.08 alpha:1.0];
            plusImg.contentMode = UIViewContentModeScaleAspectFit;
            plusImg.frame = centerPill.bounds;
            [centerPill addSubview:plusImg];

            _plusContainer = plusWrap;
            [btn addSubview:plusWrap];
            [_tabIcons addObject:[UIImageView new]];
            [_tabLabels addObject:[UILabel new]];
        } else {
            UIImageView *iv = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbols[i]
                                                                         withConfiguration:symCfg]];
            iv.contentMode = UIViewContentModeScaleAspectFit;
            iv.userInteractionEnabled = NO;
            iv.tag = 700 + (NSInteger)i;
            [btn addSubview:iv];

            if (i == 1) {
                UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(0.0, 0.0, 6.0, 6.0)];
                dot.backgroundColor = [UIColor colorWithRed:0.996 green:0.173 blue:0.333 alpha:1.0];
                dot.layer.cornerRadius = 3.0;
                dot.userInteractionEnabled = NO;
                dot.tag = 801;
                [btn addSubview:dot];
            } else if (i == 3) {
                UILabel *badge = [[UILabel alloc] initWithFrame:CGRectMake(0.0, 0.0, 14.0, 14.0)];
                badge.text = @"2";
                badge.font = [UIFont monospacedDigitSystemFontOfSize:9.0 weight:UIFontWeightBold];
                badge.textColor = [UIColor whiteColor];
                badge.backgroundColor = [UIColor colorWithRed:0.996 green:0.173 blue:0.333 alpha:1.0];
                badge.textAlignment = NSTextAlignmentCenter;
                badge.layer.cornerRadius = 7.0;
                badge.clipsToBounds = YES;
                badge.userInteractionEnabled = NO;
                badge.tag = 803;
                [btn addSubview:badge];
            }

            UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectZero];
            lbl.text = titles[i];
            lbl.font = [UIFont systemFontOfSize:9.0 weight:UIFontWeightMedium];
            lbl.textAlignment = NSTextAlignmentCenter;
            lbl.userInteractionEnabled = NO;
            [btn addSubview:lbl];

            [_tabIcons addObject:iv];
            [_tabLabels addObject:lbl];
        }

        [_tabButtons addObject:btn];
        [self addSubview:btn];
    }

    _pillPanGesture = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePreviewPillPan:)];
    _pillPanGesture.delegate = self;
    _pillPanGesture.cancelsTouchesInView = YES;
    [self addGestureRecognizer:_pillPanGesture];

    [self applyBackdropAppearanceAnimated:NO];
    return self;
}

- (void)applyBackdropAppearanceAnimated:(BOOL)animated {
    BOOL light = self.lightBackdrop;
    NSArray *colors = light
        ? @[
            (id)[UIColor colorWithRed:0.80 green:0.88 blue:0.97 alpha:1.0].CGColor,
            (id)[UIColor colorWithRed:0.96 green:0.82 blue:0.76 alpha:1.0].CGColor,
            (id)[UIColor colorWithRed:0.72 green:0.86 blue:0.90 alpha:1.0].CGColor,
        ]
        : @[
            (id)[UIColor colorWithRed:0.09 green:0.16 blue:0.28 alpha:1.0].CGColor,
            (id)[UIColor colorWithRed:0.26 green:0.17 blue:0.32 alpha:1.0].CGColor,
            (id)[UIColor colorWithRed:0.64 green:0.32 blue:0.24 alpha:1.0].CGColor,
        ];
    UIImageSymbolConfiguration *btnCfg =
        [UIImageSymbolConfiguration configurationWithPointSize:12.0 weight:UIImageSymbolWeightSemibold];
    UIImage *toggleImg = [UIImage systemImageNamed:(light ? @"moon.fill" : @"sun.max.fill")
                                   withConfiguration:btnCfg];
    [self.backdropToggleBtn setImage:toggleImg forState:UIControlStateNormal];

    void (^applyChrome)(void) = ^{
        self.orbA.backgroundColor = light
            ? [UIColor colorWithRed:1.0 green:0.68 blue:0.46 alpha:0.42]
            : [UIColor colorWithRed:0.96 green:0.72 blue:0.56 alpha:0.36];
        self.orbB.backgroundColor = light
            ? [UIColor colorWithRed:0.18 green:0.74 blue:0.92 alpha:0.34]
            : [UIColor colorWithRed:0.24 green:0.84 blue:0.86 alpha:0.30];
        self.mockAuthor.textColor = light
            ? [UIColor colorWithWhite:0.08 alpha:0.88]
            : [UIColor colorWithWhite:1.0 alpha:0.92];
        self.mockCaption.textColor = light
            ? [UIColor colorWithWhite:0.12 alpha:0.66]
            : [UIColor colorWithWhite:1.0 alpha:0.72];
        self.scrubberTrack.backgroundColor = light
            ? [UIColor colorWithWhite:0.08 alpha:0.18]
            : [UIColor colorWithWhite:1.0 alpha:0.28];
        self.scrubberFill.backgroundColor = light
            ? [UIColor colorWithWhite:0.08 alpha:0.82]
            : [UIColor colorWithWhite:1.0 alpha:0.92];
        self.scrubberThumb.backgroundColor = light
            ? [UIColor colorWithWhite:0.08 alpha:0.92]
            : [UIColor whiteColor];
        self.homeIndicator.backgroundColor = light
            ? [UIColor colorWithWhite:0.08 alpha:0.74]
            : [UIColor colorWithWhite:1.0 alpha:0.86];
        self.railAvatarDot.backgroundColor = light
            ? [UIColor colorWithWhite:0.10 alpha:0.22]
            : [UIColor colorWithWhite:1.0 alpha:0.34];
        self.railAvatarDot.layer.borderColor = light
            ? [UIColor colorWithWhite:0.08 alpha:0.48].CGColor
            : [UIColor colorWithWhite:1.0 alpha:0.78].CGColor;
        for (UIImageView *iv in self.railIcons) {
            iv.tintColor = light
                ? [UIColor colorWithWhite:0.10 alpha:0.72]
                : [UIColor colorWithWhite:1.0 alpha:0.80];
        }
        self.backdropToggleBtn.backgroundColor = light
            ? [UIColor colorWithWhite:0.0 alpha:0.10]
            : [UIColor colorWithWhite:1.0 alpha:0.14];
        self.backdropToggleBtn.layer.borderColor = light
            ? [UIColor colorWithWhite:0.0 alpha:0.14].CGColor
            : [UIColor colorWithWhite:1.0 alpha:0.22].CGColor;
        self.backdropToggleBtn.tintColor = light
            ? [UIColor colorWithWhite:0.10 alpha:0.88]
            : [UIColor colorWithWhite:1.0 alpha:0.92];
    };

    if (animated && !KyoTokReduceMotion()) {
        CABasicAnimation *anim = [CABasicAnimation animationWithKeyPath:@"colors"];
        anim.fromValue = self.sceneGradient.colors;
        anim.toValue = colors;
        anim.duration = 0.24;
        [self.sceneGradient addAnimation:anim forKey:@"colors"];
        self.sceneGradient.colors = colors;
        [UIView animateWithDuration:0.24 animations:applyChrome];
    } else {
        self.sceneGradient.colors = colors;
        applyChrome();
    }
}

- (void)handleBackdropToggleTap {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h impactOccurred];
    self.lightBackdrop = !self.lightBackdrop;
    [self applyBackdropAppearanceAnimated:YES];
    [self refreshAnimated:YES];
}

- (NSInteger)nearestSelectablePreviewTabForX:(CGFloat)x width:(CGFloat)capW {
    NSUInteger count = self.tabButtons.count;
    if (count == 0 || capW <= 0.0) return 0;
    CGFloat slotW = capW / (CGFloat)count;
    NSInteger best = 0;
    CGFloat bestDist = CGFLOAT_MAX;
    for (NSUInteger i = 0; i < count; i++) {
        if (i == 2) continue;
        CGFloat center = ((CGFloat)i + 0.5) * slotW;
        CGFloat dist = fabs(center - x);
        if (dist < bestDist) {
            bestDist = dist;
            best = (NSInteger)i;
        }
    }
    return best;
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if (gestureRecognizer != self.pillPanGesture) return YES;
    if (![KyoTokSettings tabGlassPillEnabled]) return NO;
    CGPoint pt = [gestureRecognizer locationInView:self];
    return CGRectContainsPoint(CGRectInset(self.glassView.frame, -4.0, -8.0), pt);
}

- (void)handlePreviewPillPan:(UIPanGestureRecognizer *)pan {
    if (![KyoTokSettings tabGlassPillEnabled]) return;
    CGFloat capW = CGRectGetWidth(self.glassView.bounds);
    CGFloat capH = CGRectGetHeight(self.glassView.bounds);
    NSUInteger count = self.tabButtons.count;
    if (capW <= 1.0 || count == 0) return;

    CGFloat slotW = capW / (CGFloat)count;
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
        self.dragHoverIndex = [self nearestSelectablePreviewTabForX:clampedCX width:capW];
        self.pillView.hidden = NO;
        if (!KyoTokReduceMotion()) {
            UIViewPropertyAnimator *lift =
                [[UIViewPropertyAnimator alloc] initWithDuration:0.0
                                                timingParameters:KyoTokSpringTiming(0.80, 0.22)];
            [lift addAnimations:^{
                self.pillView.bounds = CGRectMake(0.0, 0.0, pillW, pillH);
                self.pillView.center = CGPointMake(clampedCX, capMidY);
                self.pillView.transform = CGAffineTransformMakeScale(1.06, 1.08);
                self.glassView.transform = CGAffineTransformMakeScale(1.015, 1.02);
                self.shadowHost.transform = CGAffineTransformMakeScale(1.015, 1.02);
            }];
            self.pillAnimator = lift;
            [lift startAnimation];
        } else {
            self.pillView.bounds = CGRectMake(0.0, 0.0, pillW, pillH);
            self.pillView.center = CGPointMake(clampedCX, capMidY);
        }
    } else if (pan.state == UIGestureRecognizerStateChanged) {
        if (self.pillAnimator) {
            [self.pillAnimator stopAnimation:YES];
            self.pillAnimator = nil;
        }
        self.pillView.center = CGPointMake(clampedCX, capMidY);
        NSInteger hover = [self nearestSelectablePreviewTabForX:clampedCX width:capW];
        if (hover >= 0 && hover != self.dragHoverIndex) {
            self.dragHoverIndex = hover;
        }
    } else if (pan.state == UIGestureRecognizerStateEnded ||
               pan.state == UIGestureRecognizerStateCancelled ||
               pan.state == UIGestureRecognizerStateFailed) {
        CGPoint vel = [pan velocityInView:self.glassView.contentView];
        CGFloat projectedCX = MAX(minCX, MIN(maxCX, loc.x + vel.x * 0.085));
        NSInteger targetIdx = (pan.state == UIGestureRecognizerStateEnded)
            ? [self nearestSelectablePreviewTabForX:projectedCX width:capW]
            : self.selectedTabIndex;
        self.dragHoverIndex = -1;
        self.selectedTabIndex = targetIdx;
        CGFloat targetCX = ((CGFloat)targetIdx + 0.5) * slotW;
        if (self.pillAnimator) {
            [self.pillAnimator stopAnimation:YES];
            self.pillAnimator = nil;
        }
        // Keep isDraggingPill = YES during refresh so only tab chrome updates without fighting the settle spring.
        [self refreshAnimated:NO];
        self.isDraggingPill = NO;
        if (!KyoTokReduceMotion()) {
            UIViewPropertyAnimator *settle =
                [[UIViewPropertyAnimator alloc] initWithDuration:0.0
                                                timingParameters:KyoTokSpringTiming(0.80, 0.28)];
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
        } else {
            self.pillView.transform = CGAffineTransformIdentity;
            self.pillView.bounds = CGRectMake(0.0, 0.0, pillW, pillH);
            self.pillView.center = CGPointMake(targetCX, capMidY);
            self.glassView.transform = CGAffineTransformIdentity;
            self.shadowHost.transform = CGAffineTransformIdentity;
        }
    }
}

- (UIVisualEffect *)effectForStyle:(NSString *)styleName tintColor:(UIColor *)tintColor tintAlpha:(double)tintAlpha usedNativeTint:(BOOL *)outNative {
    if (outNative) *outNative = NO;
    Class glassClass = NSClassFromString(@"UIGlassEffect");
    if (glassClass && [glassClass respondsToSelector:@selector(effectWithStyle:)] && !KyoTokReduceTransparency()) {
        NSInteger code = [styleName isEqualToString:@"clear"] ? 1 : 0;
        UIVisualEffect *eff = [(Class<KyoTokGlassEffectFactory>)glassClass effectWithStyle:code];
        if (!eff && code == 1) {
            eff = [(Class<KyoTokGlassEffectFactory>)glassClass effectWithStyle:0];
        }
        if (eff) {
            if ([eff respondsToSelector:@selector(setInteractive:)]) {
                [(id<KyoTokGlassEffectConfigurable>)eff setInteractive:YES];
            }
            if (tintColor && tintAlpha > 0.005 && [eff respondsToSelector:@selector(setTintColor:)]) {
                [(id<KyoTokGlassEffectConfigurable>)eff setTintColor:[tintColor colorWithAlphaComponent:tintAlpha]];
                if (outNative) *outNative = YES;
            }
            return eff;
        }
    }
    return [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark];
}

- (void)handlePreviewTabTap:(UIControl *)sender {
    if (sender.tag == 2) return;
    self.selectedTabIndex = sender.tag;
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic impactOccurred];
    [self refreshAnimated:YES];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    self.sceneGradient.frame = self.bounds;

    self.orbA.frame = CGRectMake(20.0, 12.0, 108.0, 108.0);
    self.orbA.layer.cornerRadius = 54.0;
    self.orbB.frame = CGRectMake(w - 134.0, 26.0, 114.0, 114.0);
    self.orbB.layer.cornerRadius = 57.0;

    self.mockAuthor.frame = CGRectMake(14.0, 40.0, w - 70.0, 15.0);
    self.mockCaption.frame = CGRectMake(14.0, 56.0, w - 70.0, 14.0);
    self.backdropToggleBtn.frame = CGRectMake(w - 38.0, 12.0, 26.0, 26.0);
    CGFloat railH = 82.0;
    self.rightRailStack.frame = CGRectMake(w - 34.0, h - 72.0 - 18.0 - railH + 14.0, 22.0, railH);
    self.rightRailStack.alpha = (h >= 150.0) ? 1.0 : 0.0;

    CGFloat barTop = h - 72.0;
    self.scrubberTrack.frame = CGRectMake(12.0, barTop - 11.0, w - 24.0, 2.0);
    CGFloat fillW = floor((w - 24.0) * 0.42);
    self.scrubberFill.frame = CGRectMake(12.0, barTop - 11.0, fillW, 2.0);
    self.scrubberThumb.frame = CGRectMake(12.0 + fillW - 3.0, barTop - 13.0, 6.0, 6.0);

    self.homeIndicator.frame = CGRectMake(floor((w - 104.0) * 0.5), h - 9.0, 104.0, 4.0);
    if (!self.isDraggingPill) {
        [self refreshAnimated:NO];
    }
}

- (void)refreshAnimated:(BOOL)animated {
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    if (w < 120.0 || h < 90.0) return;

    NSString *styleName = [KyoTokSettings tabGlassStyle];
    NSString *themeName = [KyoTokSettings tabGlassTheme];
    NSString *tintID = [KyoTokSettings tabGlassTintID];
    double tintAlpha = [KyoTokSettings tabGlassTintAlpha];
    double radiusSetting = [KyoTokSettings tabGlassRadius];
    BOOL shadowOn = [KyoTokSettings tabGlassShadowEnabled];
    BOOL pillOn = [KyoTokSettings tabGlassPillEnabled];
    double pillAlpha = [KyoTokSettings tabGlassPillAlpha];
    BOOL autoFit = [KyoTokSettings tabGlassAutoFit];

    UIColor *tintColor = nil;
    if (tintID.length && ![tintID isEqualToString:@"none"]) {
        for (KyoTokAccentOption *opt in [KyoTokSettings allAccents]) {
            if ([opt.identifier isEqualToString:tintID]) {
                tintColor = [UIColor colorWithRed:opt.red green:opt.green blue:opt.blue alpha:1.0];
                break;
            }
        }
    }

    NSString *effectKey = [NSString stringWithFormat:@"%@|%@|%d",
                           styleName, tintID ?: @"none", (int)llround(tintAlpha * 50.0)];
    BOOL usedNativeTint = self.appliedUsedNativeTint;
    if (![self.appliedEffectKey isEqualToString:effectKey]) {
        self.glassView.effect = [self effectForStyle:styleName
                                           tintColor:tintColor
                                           tintAlpha:tintAlpha
                                      usedNativeTint:&usedNativeTint];
        self.appliedEffectKey = effectKey;
        self.appliedUsedNativeTint = usedNativeTint;
    }

    CGFloat sidePad = autoFit ? 10.0 : 6.0;
    CGFloat capW = MAX(180.0, w - sidePad * 2.0);
    CGFloat capH = 54.0;
    CGRect capFrame = CGRectMake(floor((w - capW) * 0.5), h - 72.0, capW, capH);
    CGFloat radius = (radiusSetting > 0.5) ? MIN(radiusSetting, capH * 0.5) : (capH * 0.5);

    self.shadowHost.hidden = !shadowOn;
    if (!self.isDraggingPill) {
        self.shadowHost.bounds = CGRectMake(0.0, 0.0, capW, capH);
        self.shadowHost.center = CGPointMake(CGRectGetMidX(capFrame), CGRectGetMidY(capFrame));
    }
    if (shadowOn) {
        self.shadowHost.layer.shadowPath =
            [UIBezierPath bezierPathWithRoundedRect:self.shadowHost.bounds cornerRadius:radius].CGPath;
    }

    BOOL lightMode = [themeName isEqualToString:@"light"] ||
                     ([themeName isEqualToString:@"auto"] && self.lightBackdrop);
    UIUserInterfaceStyle uiStyle = UIUserInterfaceStyleUnspecified;
    if ([themeName isEqualToString:@"dark"]) uiStyle = UIUserInterfaceStyleDark;
    else if (lightMode) uiStyle = UIUserInterfaceStyleLight;

    if (!self.isDraggingPill) {
        self.glassView.bounds = CGRectMake(0.0, 0.0, capW, capH);
        self.glassView.center = CGPointMake(CGRectGetMidX(capFrame), CGRectGetMidY(capFrame));
    }
    self.glassView.layer.cornerRadius = radius;
    self.glassView.overrideUserInterfaceStyle = uiStyle;
    self.glassView.layer.borderWidth = 0.0;
    self.tintView.frame = self.glassView.contentView.bounds;

    if (!usedNativeTint && tintColor && tintAlpha > 0.005) {
        self.tintView.hidden = NO;
        self.tintView.backgroundColor = [tintColor colorWithAlphaComponent:tintAlpha];
    } else {
        self.tintView.hidden = YES;
    }

    CGFloat slotW = capW / (CGFloat)self.tabButtons.count;
    for (NSUInteger i = 0; i < self.tabButtons.count; i++) {
        UIControl *btn = self.tabButtons[i];
        btn.frame = CGRectMake(capFrame.origin.x + (CGFloat)i * slotW, capFrame.origin.y, slotW, capH);
        if (i == 2) {
            self.plusContainer.center = CGPointMake(slotW * 0.5, capH * 0.5);
        } else {
            BOOL selected = ((NSInteger)i == self.selectedTabIndex);
            UIImageView *iv = self.tabIcons[i];
            UILabel *lbl = self.tabLabels[i];
            iv.frame = CGRectMake(floor((slotW - 21.0) * 0.5), 9.0, 21.0, 21.0);
            lbl.frame = CGRectMake(2.0, 32.0, slotW - 4.0, 12.0);
            UIColor *fg = lightMode
                ? [UIColor colorWithWhite:0.08 alpha:(selected ? 0.96 : 0.62)]
                : [UIColor colorWithWhite:1.0 alpha:(selected ? 0.98 : 0.72)];
            iv.tintColor = fg;
            lbl.textColor = fg;
            lbl.font = [UIFont systemFontOfSize:9.0 weight:(selected ? UIFontWeightSemibold : UIFontWeightMedium)];
            UIView *dot = [btn viewWithTag:801];
            if (dot) dot.frame = CGRectMake(CGRectGetMaxX(iv.frame) - 2.0, 7.0, 6.0, 6.0);
            UIView *badge = [btn viewWithTag:803];
            if (badge) badge.frame = CGRectMake(CGRectGetMaxX(iv.frame) - 6.0, 5.0, 14.0, 14.0);
        }
    }

    self.pillView.hidden = !pillOn;
    if (pillOn && !self.isDraggingPill) {
        CGRect pillFrame = CGRectMake(4.0 + (CGFloat)self.selectedTabIndex * slotW, 4.0, slotW - 8.0, capH - 8.0);
        CGFloat pillRadius = MAX(8.0, radius - 4.0);
        UIColor *pillFill = lightMode
            ? [UIColor colorWithWhite:0.0 alpha:MIN(0.32, pillAlpha * 0.58)]
            : [UIColor colorWithWhite:1.0 alpha:pillAlpha];
        UIColor *pillBorder = lightMode
            ? [UIColor colorWithWhite:1.0 alpha:0.28]
            : [UIColor colorWithWhite:1.0 alpha:0.16];
        void (^applyPill)(void) = ^{
            self.pillView.bounds = CGRectMake(0.0, 0.0, CGRectGetWidth(pillFrame), CGRectGetHeight(pillFrame));
            self.pillView.center = CGPointMake(CGRectGetMidX(pillFrame), CGRectGetMidY(pillFrame));
            self.pillView.layer.cornerRadius = pillRadius;
            self.pillView.backgroundColor = pillFill;
            self.pillView.layer.borderColor = pillBorder.CGColor;
        };
        if (animated && !KyoTokReduceMotion()) {
            if (self.pillAnimator) {
                [self.pillAnimator stopAnimation:YES];
                self.pillAnimator = nil;
            }
            UIViewPropertyAnimator *anim =
                [[UIViewPropertyAnimator alloc] initWithDuration:0.0
                                                timingParameters:KyoTokSpringTiming(0.86, 0.28)];
            [anim addAnimations:applyPill];
            __weak typeof(self) weakSelf = self;
            [anim addCompletion:^(UIViewAnimatingPosition finalPosition) {
                if (weakSelf.pillAnimator == anim) {
                    weakSelf.pillAnimator = nil;
                }
            }];
            self.pillAnimator = anim;
            [anim startAnimation];
        } else {
            applyPill();
        }
    }
}

@end

