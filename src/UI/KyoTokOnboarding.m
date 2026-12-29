#import "KyoTokOnboarding.h"
#import "KyoTokUIPrivate.h"

@interface KyoTokOnboardingView ()
@property (nonatomic, strong) UIView *dimView;
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) KyoTokSpringControl *enCard;
@property (nonatomic, strong) KyoTokSpringControl *ruCard;
@property (nonatomic, strong) UILabel *enSubLabel;
@property (nonatomic, strong) UILabel *ruSubLabel;
@property (nonatomic, strong) UIImageView *enCheckView;
@property (nonatomic, strong) UIImageView *ruCheckView;
@property (nonatomic, strong) NSArray<UILabel *> *featureLabels;
@property (nonatomic, strong) KyoTokSpringButton *continueButton;
@property (nonatomic, copy) void (^onComplete)(void);
@property (nonatomic, assign) BOOL dismissing;
@end

@implementation KyoTokOnboardingView

static UIImage *KyoTokLoadOnboardingIcon(void) {
    NSString *path = [NSBundle.mainBundle pathForResource:@"KyoTokIcon_Classic60x60@3x" ofType:@"png"];
    if (path) {
        UIImage *img = [UIImage imageWithContentsOfFile:path];
        if (img) return img;
    }
    return [UIImage imageNamed:@"KyoTokIcon_Classic60x60@3x.png"];
}

+ (instancetype)presentInView:(UIView *)host onComplete:(void (^)(void))onComplete {
    if (!host) return nil;
    KyoTokOnboardingView *view = [[KyoTokOnboardingView alloc] initWithFrame:host.bounds];
    view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    view.onComplete = onComplete;
    [view buildUI];
    [host addSubview:view];
    [view animateIn];
    return view;
}

- (void)buildUI {
    UIView *dim = [[UIView alloc] initWithFrame:CGRectZero];
    dim.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.56];
    dim.alpha = 0.0;
    dim.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:dim];
    self.dimView = dim;

    UIView *card = [[UIView alloc] initWithFrame:CGRectZero];
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.cornerRadius = 28.0;
    card.layer.borderWidth = 0.5;
    card.layer.borderColor = KyoTokCardBorderColor().CGColor;
    card.clipsToBounds = YES;
    card.alpha = 0.0;
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:card];
    self.cardView = card;

    UIVisualEffectView *bg =
        [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark]];
    bg.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    bg.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:bg];

    UIView *scrim = [[UIView alloc] initWithFrame:CGRectZero];
    scrim.backgroundColor = [UIColor colorWithRed:0.07 green:0.075 blue:0.095 alpha:0.52];
    scrim.userInteractionEnabled = NO;
    scrim.translatesAutoresizingMaskIntoConstraints = NO;
    [bg.contentView addSubview:scrim];

    UIStackView *stack = [[UIStackView alloc] initWithFrame:CGRectZero];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentFill;
    stack.spacing = 16.0;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:stack];

    // App Icon header
    UIView *iconWrap = [[UIView alloc] initWithFrame:CGRectZero];
    UIView *iconShadow = [[UIView alloc] initWithFrame:CGRectZero];
    iconShadow.layer.shadowColor = [UIColor blackColor].CGColor;
    iconShadow.layer.shadowOpacity = 0.42f;
    iconShadow.layer.shadowRadius = 16.0;
    iconShadow.layer.shadowOffset = CGSizeMake(0.0, 6.0);
    iconShadow.translatesAutoresizingMaskIntoConstraints = NO;
    [iconWrap addSubview:iconShadow];

    UIImageView *iconIV = [[UIImageView alloc] initWithImage:KyoTokLoadOnboardingIcon()];
    iconIV.contentMode = UIViewContentModeScaleAspectFill;
    iconIV.backgroundColor = [UIColor colorWithRed:0.08 green:0.09 blue:0.12 alpha:1.0];
    iconIV.layer.cornerCurve = kCACornerCurveContinuous;
    iconIV.layer.cornerRadius = 16.0;
    iconIV.layer.masksToBounds = YES;
    iconIV.layer.borderWidth = 0.5;
    iconIV.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.22].CGColor;
    iconIV.translatesAutoresizingMaskIntoConstraints = NO;
    [iconShadow addSubview:iconIV];

    [NSLayoutConstraint activateConstraints:@[
        [iconShadow.centerXAnchor constraintEqualToAnchor:iconWrap.centerXAnchor],
        [iconShadow.topAnchor constraintEqualToAnchor:iconWrap.topAnchor constant:2.0],
        [iconShadow.bottomAnchor constraintEqualToAnchor:iconWrap.bottomAnchor],
        [iconShadow.widthAnchor constraintEqualToConstant:68.0],
        [iconShadow.heightAnchor constraintEqualToConstant:68.0],
        [iconIV.topAnchor constraintEqualToAnchor:iconShadow.topAnchor],
        [iconIV.bottomAnchor constraintEqualToAnchor:iconShadow.bottomAnchor],
        [iconIV.leadingAnchor constraintEqualToAnchor:iconShadow.leadingAnchor],
        [iconIV.trailingAnchor constraintEqualToAnchor:iconShadow.trailingAnchor],
    ]];
    [stack addArrangedSubview:iconWrap];

    // Title & subtitle
    UIStackView *headerStack = [[UIStackView alloc] initWithFrame:CGRectZero];
    headerStack.axis = UILayoutConstraintAxisVertical;
    headerStack.spacing = 5.0;

    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectZero];
    titleLbl.font = KyoTokRoundedFont(22.0, UIFontWeightBold);
    titleLbl.textColor = KyoTokTextPrimary();
    titleLbl.textAlignment = NSTextAlignmentCenter;
    titleLbl.numberOfLines = 0;
    self.titleLabel = titleLbl;

    UILabel *subLbl = [[UILabel alloc] initWithFrame:CGRectZero];
    subLbl.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightRegular];
    subLbl.textColor = KyoTokTextSecondary();
    subLbl.textAlignment = NSTextAlignmentCenter;
    subLbl.numberOfLines = 0;
    self.subtitleLabel = subLbl;

    [headerStack addArrangedSubview:titleLbl];
    [headerStack addArrangedSubview:subLbl];
    [stack addArrangedSubview:headerStack];

    // Language selector cards (English default | Русский)
    UIStackView *langRow = [[UIStackView alloc] initWithFrame:CGRectZero];
    langRow.axis = UILayoutConstraintAxisHorizontal;
    langRow.spacing = 10.0;
    langRow.distribution = UIStackViewDistributionFillEqually;

    UILabel *enSub = nil, *ruSub = nil;
    UIImageView *enChk = nil, *ruChk = nil;
    self.enCard = [self makeLanguageTileWithFlag:@"🇺🇸"
                                           title:@"English"
                                         subOut:&enSub
                                       checkOut:&enChk
                                            tag:0];
    self.ruCard = [self makeLanguageTileWithFlag:@"🇷🇺"
                                           title:@"Русский"
                                         subOut:&ruSub
                                       checkOut:&ruChk
                                            tag:1];
    self.enSubLabel = enSub;
    self.ruSubLabel = ruSub;
    self.enCheckView = enChk;
    self.ruCheckView = ruChk;

    [langRow addArrangedSubview:self.enCard];
    [langRow addArrangedSubview:self.ruCard];
    [stack addArrangedSubview:langRow];

    // Compact 3-feature strip
    KyoTokCardView *featCard = [[KyoTokCardView alloc] initWithFrame:CGRectZero];
    UIStackView *featStack = [[UIStackView alloc] initWithFrame:CGRectZero];
    featStack.axis = UILayoutConstraintAxisVertical;
    featStack.spacing = 10.0;
    featStack.translatesAutoresizingMaskIntoConstraints = NO;
    [featCard addSubview:featStack];

    NSArray<NSString *> *symbols = @[ @"sparkles", @"shield.lefthalf.filled", @"flame.fill" ];
    NSMutableArray<UILabel *> *featLabels = [NSMutableArray arrayWithCapacity:3];
    UIImageSymbolConfiguration *featCfg =
        [UIImageSymbolConfiguration configurationWithPointSize:14.0 weight:UIFontWeightSemibold];
    UIColor *accent = KyoTokAccentColor();

    for (NSString *sym in symbols) {
        UIStackView *row = [[UIStackView alloc] initWithFrame:CGRectZero];
        row.axis = UILayoutConstraintAxisHorizontal;
        row.alignment = UIStackViewAlignmentCenter;
        row.spacing = 10.0;

        UIImageView *iv = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:sym withConfiguration:featCfg]];
        iv.tintColor = accent;
        iv.contentMode = UIViewContentModeScaleAspectFit;
        iv.translatesAutoresizingMaskIntoConstraints = NO;
        [iv.widthAnchor constraintEqualToConstant:20.0].active = YES;
        [iv.heightAnchor constraintEqualToConstant:20.0].active = YES;

        UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectZero];
        lbl.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
        lbl.textColor = [UIColor colorWithWhite:1.0 alpha:0.88];
        lbl.numberOfLines = 2;
        [featLabels addObject:lbl];

        [row addArrangedSubview:iv];
        [row addArrangedSubview:lbl];
        [featStack addArrangedSubview:row];
    }
    self.featureLabels = [featLabels copy];

    [NSLayoutConstraint activateConstraints:@[
        [featStack.topAnchor constraintEqualToAnchor:featCard.topAnchor constant:12.0],
        [featStack.bottomAnchor constraintEqualToAnchor:featCard.bottomAnchor constant:-12.0],
        [featStack.leadingAnchor constraintEqualToAnchor:featCard.leadingAnchor constant:14.0],
        [featStack.trailingAnchor constraintEqualToAnchor:featCard.trailingAnchor constant:-14.0],
    ]];
    [stack addArrangedSubview:featCard];

    // Primary Continue pill button
    KyoTokSpringButton *cta = [KyoTokSpringButton buttonWithType:UIButtonTypeCustom];
    cta.backgroundColor = accent;
    cta.layer.cornerCurve = kCACornerCurveContinuous;
    cta.layer.cornerRadius = 15.0;
    cta.titleLabel.font = KyoTokRoundedFont(16.0, UIFontWeightSemibold);
    [cta setTitleColor:KyoTokInkOnAccent(accent) forState:UIControlStateNormal];
    [cta.heightAnchor constraintEqualToConstant:48.0].active = YES;
    [cta addTarget:self action:@selector(handleContinueTap) forControlEvents:UIControlEventTouchUpInside];
    self.continueButton = cta;
    [stack addArrangedSubview:cta];

    [NSLayoutConstraint activateConstraints:@[
        [dim.topAnchor constraintEqualToAnchor:self.topAnchor],
        [dim.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [dim.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [dim.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],

        [card.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [card.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [card.widthAnchor constraintLessThanOrEqualToConstant:350.0],
        [card.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.leadingAnchor constant:18.0],
        [card.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-18.0],

        [bg.topAnchor constraintEqualToAnchor:card.topAnchor],
        [bg.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
        [bg.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [bg.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],

        [scrim.topAnchor constraintEqualToAnchor:bg.contentView.topAnchor],
        [scrim.bottomAnchor constraintEqualToAnchor:bg.contentView.bottomAnchor],
        [scrim.leadingAnchor constraintEqualToAnchor:bg.contentView.leadingAnchor],
        [scrim.trailingAnchor constraintEqualToAnchor:bg.contentView.trailingAnchor],

        [stack.topAnchor constraintEqualToAnchor:card.topAnchor constant:22.0],
        [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-20.0],
        [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:20.0],
        [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-20.0],
    ]];

    NSLayoutConstraint *preferredWidth = [card.widthAnchor constraintEqualToConstant:350.0];
    preferredWidth.priority = UILayoutPriorityDefaultHigh;
    preferredWidth.active = YES;

    [self applyLocalizedContentAnimated:NO];
}

- (KyoTokSpringControl *)makeLanguageTileWithFlag:(NSString *)flag
                                            title:(NSString *)title
                                           subOut:(UILabel * __autoreleasing *)subOut
                                         checkOut:(UIImageView * __autoreleasing *)checkOut
                                              tag:(NSInteger)tag {
    KyoTokSpringControl *tile = [[KyoTokSpringControl alloc] initWithFrame:CGRectZero];
    tile.tag = tag;
    tile.layer.cornerCurve = kCACornerCurveContinuous;
    tile.layer.cornerRadius = 16.0;
    tile.isAccessibilityElement = YES;
    tile.accessibilityLabel = title;
    tile.accessibilityTraits = UIAccessibilityTraitButton;
    [tile.heightAnchor constraintEqualToConstant:78.0].active = YES;
    [tile addTarget:self action:@selector(handleLanguageTap:) forControlEvents:UIControlEventTouchUpInside];

    UILabel *flagLbl = [[UILabel alloc] initWithFrame:CGRectZero];
    flagLbl.text = flag;
    flagLbl.font = [UIFont systemFontOfSize:22.0];
    flagLbl.userInteractionEnabled = NO;
    flagLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [tile addSubview:flagLbl];

    UIImageView *chk = [[UIImageView alloc] initWithFrame:CGRectZero];
    chk.contentMode = UIViewContentModeScaleAspectFit;
    chk.userInteractionEnabled = NO;
    chk.translatesAutoresizingMaskIntoConstraints = NO;
    [tile addSubview:chk];

    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectZero];
    titleLbl.text = title;
    titleLbl.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
    titleLbl.textColor = KyoTokTextPrimary();
    titleLbl.userInteractionEnabled = NO;
    titleLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [tile addSubview:titleLbl];

    UILabel *subLbl = [[UILabel alloc] initWithFrame:CGRectZero];
    subLbl.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightMedium];
    subLbl.textColor = KyoTokTextSecondary();
    subLbl.userInteractionEnabled = NO;
    subLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [tile addSubview:subLbl];

    [NSLayoutConstraint activateConstraints:@[
        [flagLbl.topAnchor constraintEqualToAnchor:tile.topAnchor constant:11.0],
        [flagLbl.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:13.0],

        [chk.topAnchor constraintEqualToAnchor:tile.topAnchor constant:12.0],
        [chk.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-12.0],
        [chk.widthAnchor constraintEqualToConstant:19.0],
        [chk.heightAnchor constraintEqualToConstant:19.0],

        [titleLbl.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:13.0],
        [titleLbl.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-12.0],
        [titleLbl.bottomAnchor constraintEqualToAnchor:subLbl.topAnchor constant:-1.0],

        [subLbl.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:13.0],
        [subLbl.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-12.0],
        [subLbl.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor constant:-10.0],
    ]];

    if (subOut) *subOut = subLbl;
    if (checkOut) *checkOut = chk;
    return tile;
}

- (void)applyLocalizedContentAnimated:(BOOL)animated {
    BOOL isRU = [KyoTokSettings isRussianLanguage];
    UIColor *accent = KyoTokAccentColor();
    UIImageSymbolConfiguration *chkCfg =
        [UIImageSymbolConfiguration configurationWithPointSize:16.5 weight:UIFontWeightSemibold];

    void (^apply)(void) = ^{
        self.titleLabel.text = isRU ? @"Добро пожаловать в KyoTok" : @"Welcome to KyoTok";
        self.subtitleLabel.text = isRU
            ? @"Выбери язык интерфейса для начала"
            : @"Choose your interface language to get started";

        self.enSubLabel.text = isRU ? @"По умолчанию" : @"Default";
        self.ruSubLabel.text = isRU ? @"Русский язык" : @"Russian";

        BOOL enSelected = !isRU;
        BOOL ruSelected = isRU;

        self.enCard.backgroundColor = enSelected ? [accent colorWithAlphaComponent:0.20]
                                                 : [UIColor colorWithWhite:1.0 alpha:0.06];
        self.enCard.layer.borderWidth = enSelected ? 1.5 : 0.5;
        self.enCard.layer.borderColor = enSelected
            ? [accent colorWithAlphaComponent:0.88].CGColor
            : [UIColor colorWithWhite:1.0 alpha:0.12].CGColor;
        self.enCheckView.image = [UIImage systemImageNamed:(enSelected ? @"checkmark.circle.fill" : @"circle")
                                         withConfiguration:chkCfg];
        self.enCheckView.tintColor = enSelected ? accent : [UIColor colorWithWhite:1.0 alpha:0.26];

        self.ruCard.backgroundColor = ruSelected ? [accent colorWithAlphaComponent:0.20]
                                                 : [UIColor colorWithWhite:1.0 alpha:0.06];
        self.ruCard.layer.borderWidth = ruSelected ? 1.5 : 0.5;
        self.ruCard.layer.borderColor = ruSelected
            ? [accent colorWithAlphaComponent:0.88].CGColor
            : [UIColor colorWithWhite:1.0 alpha:0.12].CGColor;
        self.ruCheckView.image = [UIImage systemImageNamed:(ruSelected ? @"checkmark.circle.fill" : @"circle")
                                         withConfiguration:chkCfg];
        self.ruCheckView.tintColor = ruSelected ? accent : [UIColor colorWithWhite:1.0 alpha:0.26];

        NSArray<NSString *> *texts = isRU
            ? @[
                @"Liquid Glass, эффекты профиля и питомец",
                @"Без рекламы, водяных знаков и блокировок",
                @"Авто-огоньки, призрак и расширенные репосты",
              ]
            : @[
                @"Liquid Glass UI, profile effects & pixel pet",
                @"No ads, watermark-free saves & region unlock",
                @"Auto-streaks, ghost mode & repost tools",
              ];
        for (NSUInteger i = 0; i < MIN(self.featureLabels.count, texts.count); i++) {
            self.featureLabels[i].text = texts[i];
        }

        [self.continueButton setTitle:(isRU ? @"Продолжить" : @"Continue") forState:UIControlStateNormal];
    };

    if (animated && !KyoTokReduceMotion()) {
        [UIView transitionWithView:self.cardView
                          duration:0.18
                           options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction
                        animations:apply
                        completion:nil];
    } else {
        apply();
    }
}

- (void)handleLanguageTap:(UIControl *)sender {
    NSString *target = (sender.tag == 1) ? @"ru" : @"en";
    if (![[KyoTokSettings languageCode] isEqualToString:target]) {
        UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
        [h impactOccurred];
        [KyoTokSettings setLanguageCode:target];
        [self applyLocalizedContentAnimated:YES];
    }
}

- (void)handleContinueTap {
    if (self.dismissing) return;
    self.dismissing = YES;
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [h impactOccurred];
    [KyoTokSettings setHasCompletedOnboarding:YES];

    void (^finish)(void) = ^{
        [self removeFromSuperview];
        if (self.onComplete) self.onComplete();
        [KyoTokGlassPanel showToast:KyoTokL(@"KyoTok готов · Открой через меню или Настройки",
                                            @"KyoTok ready · Open from Side Menu or Settings")];
    };

    if (KyoTokReduceMotion()) {
        [UIView animateWithDuration:0.16 animations:^{
            self.dimView.alpha = 0.0;
            self.cardView.alpha = 0.0;
        } completion:^(BOOL finished) {
            finish();
        }];
        return;
    }

    UIViewPropertyAnimator *outAnim =
        [[UIViewPropertyAnimator alloc] initWithDuration:0.22
                                        timingParameters:KyoTokEaseOutTiming()];
    [outAnim addAnimations:^{
        self.dimView.alpha = 0.0;
        self.cardView.alpha = 0.0;
        self.cardView.transform = CGAffineTransformMakeScale(0.94, 0.94);
    }];
    [outAnim addCompletion:^(UIViewAnimatingPosition finalPosition) {
        finish();
    }];
    [outAnim startAnimation];
}

- (void)animateIn {
    if (KyoTokReduceMotion()) {
        [UIView animateWithDuration:0.18 animations:^{
            self.dimView.alpha = 1.0;
            self.cardView.alpha = 1.0;
        }];
        return;
    }
    self.cardView.transform = CGAffineTransformMakeScale(0.90, 0.90);
    UIViewPropertyAnimator *inAnim =
        [[UIViewPropertyAnimator alloc] initWithDuration:0.0
                                        timingParameters:KyoTokSpringTiming(0.86, 0.34)];
    [inAnim addAnimations:^{
        self.dimView.alpha = 1.0;
        self.cardView.alpha = 1.0;
        self.cardView.transform = CGAffineTransformIdentity;
    }];
    [inAnim startAnimation];
}

@end
