#import "KyoTokUIPrivate.h"
#import <objc/runtime.h>

static void KyoTokWaitForModalDismissal(UIViewController *modal, NSUInteger attempts, dispatch_block_t completion) {
    if (!modal.presentingViewController && !modal.viewIfLoaded.window) {
        completion();
        return;
    }
    if (attempts == 0) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 20), dispatch_get_main_queue(), ^{
        KyoTokWaitForModalDismissal(modal, attempts - 1, completion);
    });
}

void KyoTokAfterModalDismisses(UIViewController *modal, dispatch_block_t completion) {
    KyoTokWaitForModalDismissal(modal, 30, completion);
}

@interface KyoTokFilePickerDelegate : NSObject <UIDocumentPickerDelegate>
@property (nonatomic, copy) void (^completion)(NSURL *url);
@end

@implementation KyoTokFilePickerDelegate

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *url = urls.firstObject;
    if (!url) return;
    void (^completion)(NSURL *) = self.completion;
    KyoTokAfterModalDismisses(controller, ^{ completion(url); });
}

@end

void KyoTokPickFile(UIViewController *presenter, NSArray<UTType *> *types, void (^completion)(NSURL *)) {
    if (!presenter.viewIfLoaded.window || presenter.presentedViewController) return;
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:types asCopy:YES];
    KyoTokFilePickerDelegate *delegate = [KyoTokFilePickerDelegate new];
    delegate.completion = completion;
    picker.delegate = delegate;
    objc_setAssociatedObject(picker, @selector(documentPicker:didPickDocumentsAtURLs:), delegate, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [presenter presentViewController:picker animated:YES completion:nil];
}

void KyoTokAnchorPopover(UIPopoverPresentationController *popover, UIViewController *presenter, UIView *source) {
    UIView *anchor = source.window == presenter.view.window && source.window ? source : presenter.view;
    popover.sourceView = anchor;
    popover.sourceRect = anchor.bounds;
}

#pragma mark - Design tokens & motion helpers

UIColor *KyoTokAccentColor(void) {
    KyoTokAccentOption *opt = [KyoTokSettings activeAccentOption];
    return [UIColor colorWithRed:opt.red green:opt.green blue:opt.blue alpha:1.0];
}

UIColor *KyoTokInkOnAccent(UIColor *accent) {
    return KyoTokColorLuminance(accent) > 0.66
        ? [UIColor colorWithWhite:0.08 alpha:0.96]
        : [UIColor colorWithWhite:1.0 alpha:0.98];
}

UIColor *KyoTokSwitchTintColor(UIColor *accent) {
    // Keep white switch thumbs distinct against bright frost/silver presets.
    if (KyoTokColorLuminance(accent) > 0.78) {
        return [UIColor colorWithRed:0.42 green:0.56 blue:0.74 alpha:1.0];
    }
    return accent;
}

UIColor *KyoTokTextPrimary(void) {
    return [UIColor colorWithWhite:1.0 alpha:0.95];
}

UIColor *KyoTokTextSecondary(void) {
    return [UIColor colorWithWhite:1.0 alpha:(KyoTokIncreaseContrast() ? 0.72 : 0.56)];
}

UIColor *KyoTokTextMuted(void) {
    return [UIColor colorWithWhite:1.0 alpha:(KyoTokIncreaseContrast() ? 0.58 : 0.42)];
}

UIColor *KyoTokSurfaceFill(void) {
    if (KyoTokReduceTransparency()) {
        return [UIColor colorWithRed:0.13 green:0.135 blue:0.15 alpha:1.0];
    }
    return [UIColor colorWithWhite:1.0 alpha:(KyoTokIncreaseContrast() ? 0.13 : 0.085)];
}

UIColor *KyoTokSurfacePressedFill(void) {
    if (KyoTokReduceTransparency()) {
        return [UIColor colorWithRed:0.19 green:0.20 blue:0.22 alpha:1.0];
    }
    return [UIColor colorWithWhite:1.0 alpha:0.12];
}

UIColor *KyoTokHairlineColor(void) {
    return [UIColor colorWithWhite:1.0 alpha:(KyoTokIncreaseContrast() ? 0.22 : 0.095)];
}

UIColor *KyoTokCardBorderColor(void) {
    return [UIColor colorWithWhite:1.0 alpha:(KyoTokIncreaseContrast() ? 0.28 : 0.12)];
}

UIFont *KyoTokRoundedFont(CGFloat size, UIFontWeight weight) {
    UIFont *base = [UIFont systemFontOfSize:size weight:weight];
    UIFontDescriptor *desc = [base.fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignRounded];
    return desc ? [UIFont fontWithDescriptor:desc size:size] : base;
}

const CGFloat KyoTokSpaceXS = 4.0;
const CGFloat KyoTokSpaceSM = 8.0;
const CGFloat KyoTokSpaceMD = 12.0;
const CGFloat KyoTokSpaceLG = 16.0;
const CGFloat KyoTokSpaceXL = 20.0;
const CGFloat KyoTokCardRadius = 20.0;


// Full-screen menu backdrop uses a frosted UIBlurEffect material rather than UIGlassEffect(style: 1):
// on iOS 26/27 a full-screen Clear UIGlassEffect refracts/duplicates feed edges with zero blur.
// Floating chrome (toggle, X/+, toast) keeps UIGlassEffect Regular.
UIVisualEffect *KyoTokBackdropGlassEffect(void) {
    if (KyoTokReduceTransparency()) return nil;
    return [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark];
}

UIVisualEffect *KyoTokFloatingGlassEffect(BOOL interactive) {
    if (KyoTokReduceTransparency()) return nil;
    Class glassClass = NSClassFromString(@"UIGlassEffect");
    if (glassClass && [glassClass respondsToSelector:@selector(effectWithStyle:)]) {
        UIVisualEffect *effect = [(Class<KyoTokGlassEffectFactory>)glassClass effectWithStyle:0];
        if (effect) {
            if (interactive && [effect respondsToSelector:@selector(setInteractive:)]) {
                [(id<KyoTokGlassEffectConfigurable>)effect setInteractive:YES];
            }
            return effect;
        }
    }
    return [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark];
}

#pragma mark - Fluid motion helpers

UISpringTimingParameters *KyoTokSpringTiming(CGFloat dampingRatio, CGFloat response) {
    CGFloat omega = (CGFloat)(2.0 * M_PI) / MAX(response, 0.04);
    CGFloat stiffness = omega * omega;
    CGFloat damping = 2.0 * dampingRatio * omega;
    return [[UISpringTimingParameters alloc] initWithMass:1.0
                                                stiffness:stiffness
                                                  damping:damping
                                          initialVelocity:CGVectorMake(0.0, 0.0)];
}

UICubicTimingParameters *KyoTokEaseOutTiming(void) {
    return [[UICubicTimingParameters alloc] initWithControlPoint1:CGPointMake(0.23, 1.0)
                                                    controlPoint2:CGPointMake(0.32, 1.0)];
}

void KyoTokAnimatePressScale(UIView *view, BOOL highlighted, CGFloat pressedScale) {
    if (!view || KyoTokReduceMotion()) {
        [UIView animateWithDuration:0.12 animations:^{
            view.alpha = highlighted ? 0.72 : 1.0;
        }];
        return;
    }
    UIViewPropertyAnimator *anim =
        [[UIViewPropertyAnimator alloc] initWithDuration:0.0
                                        timingParameters:KyoTokSpringTiming(0.90, 0.18)];
    [anim addAnimations:^{
        view.transform = highlighted
            ? CGAffineTransformMakeScale(pressedScale, pressedScale)
            : CGAffineTransformIdentity;
        view.alpha = highlighted ? 0.88 : 1.0;
    }];
    [anim startAnimation];
}

void KyoTokRunInitialCascade(NSArray<UIView *> *views) {
    if (views.count == 0 || KyoTokReduceMotion()) return;
    CGFloat stagger = 0.022;
    for (NSUInteger i = 0; i < views.count; i++) {
        UIView *v = views[i];
        v.alpha = 0.0;
        v.transform = CGAffineTransformMakeTranslation(0.0, 8.0);
        UIViewPropertyAnimator *anim =
            [[UIViewPropertyAnimator alloc] initWithDuration:0.20
                                            timingParameters:KyoTokEaseOutTiming()];
        [anim addAnimations:^{
            v.alpha = 1.0;
            v.transform = CGAffineTransformIdentity;
        }];
        [anim startAnimationAfterDelay:(0.02 + (CGFloat)i * stagger)];
    }
}

CGAffineTransform KyoTokAnchoredStartTransform(UIView *sourceView,
                                                      UIView *targetCard,
                                                      UIView *hostView,
                                                      CGFloat startScale,
                                                      CGFloat offsetFactor) {
    CGAffineTransform scale = CGAffineTransformMakeScale(startScale, startScale);
    if (!sourceView || !hostView || !targetCard || sourceView.window == nil) {
        return CGAffineTransformConcat(scale, CGAffineTransformMakeTranslation(0.0, 8.0));
    }
    CGPoint srcCenter = [sourceView convertPoint:CGPointMake(CGRectGetMidX(sourceView.bounds),
                                                             CGRectGetMidY(sourceView.bounds))
                                          toView:hostView];
    CGPoint tgtCenter = CGPointMake(CGRectGetMidX(hostView.bounds), CGRectGetMidY(hostView.bounds));
    CGFloat dx = (srcCenter.x - tgtCenter.x) * offsetFactor;
    CGFloat dy = (srcCenter.y - tgtCenter.y) * offsetFactor;
    return CGAffineTransformConcat(scale, CGAffineTransformMakeTranslation(dx, dy));
}


#pragma mark - Scroll view that cancels UIControl touches cleanly

@implementation KyoTokScrollView

- (BOOL)touchesShouldCancelInContentView:(UIView *)view {
    if ([view isKindOfClass:[UISlider class]] || [view isKindOfClass:[UISwitch class]]) {
        return NO;
    }
    if ([view isKindOfClass:[UIControl class]]) {
        return YES;
    }
    return [super touchesShouldCancelInContentView:view];
}

@end


#pragma mark - Shared surface & tactile primitives

@implementation KyoTokCardView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.backgroundColor = KyoTokSurfaceFill();
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.cornerRadius = KyoTokCardRadius;
    self.layer.borderWidth = 0.5;
    self.layer.borderColor = KyoTokCardBorderColor().CGColor;
    self.clipsToBounds = YES;
    return self;
}

@end


@implementation KyoTokSpringControl

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    _pressedScale = 0.975;
    return self;
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    KyoTokAnimatePressScale(self, highlighted, self.pressedScale);
}

@end


@implementation KyoTokSpringButton

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    _pressedScale = 0.965;
    return self;
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    KyoTokAnimatePressScale(self, highlighted, self.pressedScale);
}

@end


#pragma mark - Avatar shape preview thumbnail

@implementation KyoTokAvatarShapePreviewView

- (instancetype)initWithShapeID:(NSString *)shapeID fillColor:(UIColor *)fillColor strokeColor:(UIColor *)strokeColor {
    self = [super initWithFrame:CGRectMake(0.0, 0.0, 26.0, 26.0)];
    if (!self) return nil;
    _shapeID = [shapeID copy];
    self.userInteractionEnabled = NO;
    _shapeLayer = [CAShapeLayer layer];
    _shapeLayer.fillColor = fillColor.CGColor;
    _shapeLayer.strokeColor = strokeColor.CGColor;
    _shapeLayer.lineWidth = 1.3;
    [self.layer addSublayer:_shapeLayer];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (CGRectIsEmpty(self.bounds)) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.shapeLayer.frame = self.bounds;
    CGPathRef path = KyoTokCopyAvatarShapePath(self.shapeID, CGRectInset(self.bounds, 1.5, 1.5));
    self.shapeLayer.path = path;
    if (path) CGPathRelease(path);
    [CATransaction commit];
}

@end


#pragma mark - Grouped row controls

@implementation KyoTokToggleRow

- (instancetype)initWithItem:(KyoTokSettingItem *)item isOn:(BOOL)isOn showSeparator:(BOOL)showSeparator {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    _item = item;
    self.backgroundColor = [UIColor clearColor];
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = item.title;
    self.accessibilityHint = item.subtitle;
    self.accessibilityTraits = UIAccessibilityTraitButton;

    UIImageSymbolConfiguration *iconConfig =
        [UIImageSymbolConfiguration configurationWithPointSize:16.5 weight:UIImageSymbolWeightRegular];
    _iconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:item.symbol
                                                           withConfiguration:iconConfig]];
    _iconView.contentMode = UIViewContentModeScaleAspectFit;
    _iconView.userInteractionEnabled = NO;
    _iconView.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_iconView];

    _titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _titleLabel.text = item.title;
    _titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium];
    _titleLabel.textColor = KyoTokTextPrimary();
    _titleLabel.numberOfLines = 2;
    _titleLabel.userInteractionEnabled = NO;

    _subtitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _subtitleLabel.text = item.subtitle;
    _subtitleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightRegular];
    _subtitleLabel.textColor = KyoTokTextSecondary();
    _subtitleLabel.numberOfLines = 2;
    _subtitleLabel.userInteractionEnabled = NO;

    UIStackView *textStack = [[UIStackView alloc] initWithArrangedSubviews:@[ _titleLabel, _subtitleLabel ]];
    textStack.axis = UILayoutConstraintAxisVertical;
    textStack.spacing = 2.0;
    textStack.userInteractionEnabled = NO;
    textStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:textStack];

    _toggleSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _toggleSwitch.on = isOn;
    _toggleSwitch.onTintColor = KyoTokSwitchTintColor(KyoTokAccentColor());
    _toggleSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    _toggleSwitch.isAccessibilityElement = NO;
    [_toggleSwitch addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
    [self addSubview:_toggleSwitch];

    [textStack setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [_toggleSwitch setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [_toggleSwitch setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    _separatorView = [[UIView alloc] initWithFrame:CGRectZero];
    _separatorView.backgroundColor = KyoTokHairlineColor();
    _separatorView.hidden = !showSeparator;
    _separatorView.userInteractionEnabled = NO;
    _separatorView.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_separatorView];

    CGFloat hairline = KyoTokHairline();
    [NSLayoutConstraint activateConstraints:@[
        [self.heightAnchor constraintGreaterThanOrEqualToConstant:56.0],

        [_iconView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:KyoTokSpaceLG],
        [_iconView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_iconView.widthAnchor constraintEqualToConstant:22.0],
        [_iconView.heightAnchor constraintEqualToConstant:22.0],

        [textStack.leadingAnchor constraintEqualToAnchor:_iconView.trailingAnchor constant:KyoTokSpaceMD],
        [textStack.topAnchor constraintEqualToAnchor:self.topAnchor constant:10.0],
        [textStack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-10.0],
        [textStack.trailingAnchor constraintLessThanOrEqualToAnchor:_toggleSwitch.leadingAnchor constant:-KyoTokSpaceMD],

        [_toggleSwitch.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-KyoTokSpaceLG],
        [_toggleSwitch.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],

        [_separatorView.leadingAnchor constraintEqualToAnchor:textStack.leadingAnchor],
        [_separatorView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [_separatorView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [_separatorView.heightAnchor constraintEqualToConstant:hairline],
    ]];

    [self addTarget:self action:@selector(handleRowTap) forControlEvents:UIControlEventTouchUpInside];
    [self applyVisualStateForOn:isOn animated:NO];
    return self;
}

- (void)applyVisualStateForOn:(BOOL)isOn animated:(BOOL)animated {
    UIColor *accent = KyoTokAccentColor();
    self.accessibilityValue = isOn ? KyoTokL(@"Включено", @"On") : KyoTokL(@"Выключено", @"Off");
    void (^updates)(void) = ^{
        self.iconView.tintColor = isOn ? accent : KyoTokTextSecondary();
    };
    if (animated) {
        [UIView animateWithDuration:0.16 animations:updates];
    } else {
        updates();
    }
}

- (void)handleRowTap {
    BOOL nextState = !self.toggleSwitch.isOn;
    [self.toggleSwitch setOn:nextState animated:YES];
    [self switchChanged:self.toggleSwitch];
}

- (void)switchChanged:(UISwitch *)sender {
    [self applyVisualStateForOn:sender.isOn animated:YES];
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic impactOccurred];
    if (self.onToggle) {
        self.onToggle(self.item.identifier, sender.isOn);
    }
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    self.backgroundColor = highlighted ? KyoTokSurfacePressedFill() : [UIColor clearColor];
}

@end


@implementation KyoTokNavRow

- (instancetype)initWithSymbol:(NSString *)symbol
                         title:(NSString *)title
                      subtitle:(NSString *)subtitle
                         value:(NSString *)value
                   valueActive:(BOOL)valueActive
                trailingSymbol:(NSString *)trailingSymbol
                 showSeparator:(BOOL)showSeparator {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    self.backgroundColor = [UIColor clearColor];
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = title;
    self.accessibilityValue = value;
    self.accessibilityHint = subtitle;
    self.accessibilityTraits = UIAccessibilityTraitButton;

    UIImageSymbolConfiguration *iconConfig =
        [UIImageSymbolConfiguration configurationWithPointSize:16.5 weight:UIImageSymbolWeightRegular];
    _iconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol
                                                           withConfiguration:iconConfig]];
    _iconView.tintColor = valueActive ? KyoTokAccentColor() : [UIColor colorWithWhite:1.0 alpha:0.80];
    _iconView.contentMode = UIViewContentModeScaleAspectFit;
    _iconView.userInteractionEnabled = NO;
    _iconView.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_iconView];

    _titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _titleLabel.text = title;
    _titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium];
    _titleLabel.textColor = KyoTokTextPrimary();
    _titleLabel.numberOfLines = 1;
    _titleLabel.userInteractionEnabled = NO;

    UIStackView *textStack = [[UIStackView alloc] initWithArrangedSubviews:@[ _titleLabel ]];
    textStack.axis = UILayoutConstraintAxisVertical;
    textStack.spacing = 2.0;
    textStack.userInteractionEnabled = NO;
    textStack.translatesAutoresizingMaskIntoConstraints = NO;
    if (subtitle.length > 0) {
        _subtitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _subtitleLabel.text = subtitle;
        _subtitleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightRegular];
        _subtitleLabel.textColor = KyoTokTextSecondary();
        _subtitleLabel.numberOfLines = 1;
        _subtitleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        _subtitleLabel.userInteractionEnabled = NO;
        [textStack addArrangedSubview:_subtitleLabel];
    }
    [self addSubview:textStack];

    UIImageSymbolConfiguration *chevCfg =
        [UIImageSymbolConfiguration configurationWithPointSize:12.5 weight:UIImageSymbolWeightSemibold];
    _trailingIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:(trailingSymbol ?: @"chevron.right")
                                                               withConfiguration:chevCfg]];
    _trailingIcon.tintColor = [UIColor colorWithWhite:1.0 alpha:0.32];
    _trailingIcon.contentMode = UIViewContentModeScaleAspectFit;
    _trailingIcon.userInteractionEnabled = NO;
    _trailingIcon.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_trailingIcon];

    _valueLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _valueLabel.text = value ?: @"";
    _valueLabel.font = [UIFont monospacedDigitSystemFontOfSize:13.0 weight:UIFontWeightMedium];
    _valueLabel.textColor = valueActive ? KyoTokAccentColor() : KyoTokTextMuted();
    _valueLabel.textAlignment = NSTextAlignmentRight;
    _valueLabel.userInteractionEnabled = NO;
    _valueLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [_valueLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [_valueLabel setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [self addSubview:_valueLabel];

    _separatorView = [[UIView alloc] initWithFrame:CGRectZero];
    _separatorView.backgroundColor = KyoTokHairlineColor();
    _separatorView.hidden = !showSeparator;
    _separatorView.userInteractionEnabled = NO;
    _separatorView.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_separatorView];

    CGFloat hairline = KyoTokHairline();
    [NSLayoutConstraint activateConstraints:@[
        [self.heightAnchor constraintGreaterThanOrEqualToConstant:(subtitle.length > 0 ? 54.0 : 48.0)],

        [_iconView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:KyoTokSpaceLG],
        [_iconView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_iconView.widthAnchor constraintEqualToConstant:22.0],
        [_iconView.heightAnchor constraintEqualToConstant:22.0],

        [textStack.leadingAnchor constraintEqualToAnchor:_iconView.trailingAnchor constant:KyoTokSpaceMD],
        [textStack.topAnchor constraintEqualToAnchor:self.topAnchor constant:9.0],
        [textStack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-9.0],
        [textStack.trailingAnchor constraintLessThanOrEqualToAnchor:_valueLabel.leadingAnchor constant:-KyoTokSpaceSM],

        [_valueLabel.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_valueLabel.trailingAnchor constraintEqualToAnchor:_trailingIcon.leadingAnchor constant:-6.0],

        [_trailingIcon.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-KyoTokSpaceLG],
        [_trailingIcon.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_trailingIcon.widthAnchor constraintEqualToConstant:12.0],

        [_separatorView.leadingAnchor constraintEqualToAnchor:textStack.leadingAnchor],
        [_separatorView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [_separatorView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [_separatorView.heightAnchor constraintEqualToConstant:hairline],
    ]];
    return self;
}

- (void)setFollowsInterfaceStyle:(BOOL)followsInterfaceStyle {
    _followsInterfaceStyle = followsInterfaceStyle;
    if (!followsInterfaceStyle) return;
    self.titleLabel.textColor = UIColor.labelColor;
    self.subtitleLabel.textColor = UIColor.secondaryLabelColor;
    self.valueLabel.textColor = UIColor.secondaryLabelColor;
    self.iconView.tintColor = UIColor.secondaryLabelColor;
    self.trailingIcon.tintColor = UIColor.tertiaryLabelColor;
    self.separatorView.backgroundColor = UIColor.separatorColor;
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    UIColor *pressed = self.followsInterfaceStyle ? UIColor.tertiarySystemFillColor : KyoTokSurfacePressedFill();
    self.backgroundColor = highlighted ? pressed : UIColor.clearColor;
}

@end


#pragma mark - Circular Liquid Glass icon button

@implementation KyoTokGlassCircleButton

- (instancetype)initWithSymbol:(NSString *)symbol pointSize:(CGFloat)pointSize label:(NSString *)label {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.clipsToBounds = YES;
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = label;
    self.accessibilityTraits = UIAccessibilityTraitButton;

    UIVisualEffect *effect = KyoTokFloatingGlassEffect(YES);
    if (effect) {
        UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:effect];
        blur.frame = self.bounds;
        blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        blur.userInteractionEnabled = NO;
        [self addSubview:blur];
    } else {
        self.backgroundColor = [UIColor colorWithRed:0.15 green:0.16 blue:0.18 alpha:0.95];
    }

    UIImageSymbolConfiguration *iconConfig =
        [UIImageSymbolConfiguration configurationWithPointSize:pointSize weight:UIImageSymbolWeightSemibold];
    _iconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol
                                                           withConfiguration:iconConfig]];
    _iconView.tintColor = KyoTokTextPrimary();
    _iconView.contentMode = UIViewContentModeScaleAspectFit;
    _iconView.translatesAutoresizingMaskIntoConstraints = NO;
    _iconView.userInteractionEnabled = NO;
    [self addSubview:_iconView];

    [NSLayoutConstraint activateConstraints:@[
        [_iconView.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [_iconView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
    ]];

    self.layer.borderWidth = 0.5;
    self.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:(KyoTokIncreaseContrast() ? 0.34 : 0.18)].CGColor;
    return self;
}

- (void)setSymbol:(NSString *)symbol pointSize:(CGFloat)pointSize label:(NSString *)label animated:(BOOL)animated {
    self.accessibilityLabel = label;
    UIImageSymbolConfiguration *iconConfig =
        [UIImageSymbolConfiguration configurationWithPointSize:pointSize weight:UIImageSymbolWeightSemibold];
    UIImage *image = [UIImage systemImageNamed:symbol withConfiguration:iconConfig];
    if (animated) {
        [UIView transitionWithView:self.iconView
                          duration:0.14
                           options:UIViewAnimationOptionTransitionCrossDissolve
                        animations:^{
            self.iconView.image = image;
        } completion:nil];
    } else {
        self.iconView.image = image;
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.layer.cornerRadius = MIN(self.bounds.size.width, self.bounds.size.height) / 2.0;
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    KyoTokAnimatePressScale(self, highlighted, 0.94);
}

@end


#pragma mark - Passthrough overlay window & controller

@implementation KyoTokOverlayWindow

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    if (!hit || hit == self || hit == self.rootViewController.view) {
        return nil;
    }
    return hit;
}

@end


@implementation KyoTokOverlayController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];
    self.view.userInteractionEnabled = YES;
}

- (UIStatusBarStyle)preferredStatusBarStyle {
    return UIStatusBarStyleLightContent;
}

@end

