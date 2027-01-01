#import "KyoTokUIPrivate.h"

#pragma mark - Shared modal sheet base

@implementation KyoTokModalPicker

- (UIView *)setupShellInView:(UIView *)host
                  fromSource:(UIView *)sourceView
                       title:(NSString *)title
                trailingText:(NSString *)trailingText
                 trailingOut:(UILabel * __autoreleasing *)trailingOut
                   footerBtn:(NSString *)footerTitle
                  footerTint:(UIColor *)footerTint
                  bodyHeight:(CGFloat)bodyHeight
                     content:(UIView *)bodyView {
    self.frame = host.bounds;
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.sourceView = sourceView;

    UIControl *dim = [[UIControl alloc] initWithFrame:self.bounds];
    dim.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    dim.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.38];
    dim.alpha = 0.0;
    [dim addTarget:self action:@selector(dismiss) forControlEvents:UIControlEventTouchUpInside];
    self.dimView = dim;
    [self addSubview:dim];

    UIVisualEffect *effect = KyoTokFloatingGlassEffect(NO);
    if (self.followsInterfaceStyle && [effect isKindOfClass:UIBlurEffect.class]) {
        effect = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterial];
    }
    UIView *card = nil;
    UIView *container = nil;
    if (effect) {
        UIVisualEffectView *ev = [[UIVisualEffectView alloc] initWithEffect:effect];
        ev.backgroundColor = self.followsInterfaceStyle
            ? [UIColor.systemBackgroundColor colorWithAlphaComponent:0.40]
            : [UIColor colorWithWhite:0.05 alpha:0.26];
        card = ev;
        container = ev.contentView;
    } else {
        UIView *solid = [[UIView alloc] initWithFrame:CGRectZero];
        solid.backgroundColor = self.followsInterfaceStyle
            ? UIColor.secondarySystemBackgroundColor
            : [UIColor colorWithRed:0.11 green:0.115 blue:0.13 alpha:0.98];
        card = solid;
        container = solid;
    }
    card.layer.cornerRadius = 22.0;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.borderWidth = 0.5;
    UIColor *border = self.followsInterfaceStyle ? UIColor.separatorColor : KyoTokCardBorderColor();
    card.layer.borderColor = [border resolvedColorWithTraitCollection:host.traitCollection].CGColor;
    card.clipsToBounds = YES;
    card.translatesAutoresizingMaskIntoConstraints = NO;
    self.cardView = card;
    [self addSubview:card];

    UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    titleLabel.text = title;
    titleLabel.font = KyoTokRoundedFont(16.0, UIFontWeightSemibold);
    titleLabel.textColor = self.followsInterfaceStyle ? UIColor.labelColor : KyoTokTextPrimary();
    titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [container addSubview:titleLabel];

    UILabel *metaLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    metaLabel.text = trailingText ?: @"";
    metaLabel.font = [UIFont monospacedDigitSystemFontOfSize:13.0 weight:UIFontWeightMedium];
    metaLabel.textColor = self.followsInterfaceStyle ? UIColor.secondaryLabelColor : KyoTokTextMuted();
    metaLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [container addSubview:metaLabel];
    if (trailingOut) *trailingOut = metaLabel;

    UIView *topDivider = [[UIView alloc] initWithFrame:CGRectZero];
    topDivider.backgroundColor = self.followsInterfaceStyle ? UIColor.separatorColor : KyoTokHairlineColor();
    topDivider.translatesAutoresizingMaskIntoConstraints = NO;
    [container addSubview:topDivider];

    bodyView.translatesAutoresizingMaskIntoConstraints = NO;
    [container addSubview:bodyView];

    UIView *botDivider = [[UIView alloc] initWithFrame:CGRectZero];
    botDivider.backgroundColor = topDivider.backgroundColor;
    botDivider.translatesAutoresizingMaskIntoConstraints = NO;
    [container addSubview:botDivider];

    UIButton *footerButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [footerButton setTitle:footerTitle forState:UIControlStateNormal];
    [footerButton setTitleColor:footerTint forState:UIControlStateNormal];
    footerButton.titleLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
    footerButton.translatesAutoresizingMaskIntoConstraints = NO;
    [footerButton addTarget:self action:@selector(dismiss) forControlEvents:UIControlEventTouchUpInside];
    [container addSubview:footerButton];

    CGFloat hairline = KyoTokHairline();
    UILayoutGuide *safe = self.safeAreaLayoutGuide;
    UILayoutGuide *position = self.followsInterfaceStyle ? safe : nil;
    NSLayoutXAxisAnchor *centerX = position ? position.centerXAnchor : self.centerXAnchor;
    NSLayoutYAxisAnchor *centerY = position ? position.centerYAnchor : self.centerYAnchor;
    NSLayoutDimension *availableWidth = position ? position.widthAnchor : self.widthAnchor;
    NSLayoutConstraint *width = [card.widthAnchor constraintEqualToConstant:340.0];
    width.priority = UILayoutPriorityRequired - 1;
    NSLayoutConstraint *bodySize = [bodyView.heightAnchor constraintEqualToConstant:bodyHeight];
    self.bodyHeightConstraint = bodySize;
    if (self.followsInterfaceStyle) bodySize.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [card.centerXAnchor constraintEqualToAnchor:centerX],
        [card.centerYAnchor constraintEqualToAnchor:centerY],
        [card.widthAnchor constraintLessThanOrEqualToAnchor:availableWidth constant:-32.0],
        width,
        bodySize,

        [titleLabel.topAnchor constraintEqualToAnchor:container.topAnchor constant:14.0],
        [titleLabel.leadingAnchor constraintEqualToAnchor:container.leadingAnchor constant:KyoTokSpaceLG],

        [metaLabel.centerYAnchor constraintEqualToAnchor:titleLabel.centerYAnchor],
        [metaLabel.trailingAnchor constraintEqualToAnchor:container.trailingAnchor constant:-KyoTokSpaceLG],

        [topDivider.topAnchor constraintEqualToAnchor:titleLabel.bottomAnchor constant:12.0],
        [topDivider.leadingAnchor constraintEqualToAnchor:container.leadingAnchor],
        [topDivider.trailingAnchor constraintEqualToAnchor:container.trailingAnchor],
        [topDivider.heightAnchor constraintEqualToConstant:hairline],

        [bodyView.topAnchor constraintEqualToAnchor:topDivider.bottomAnchor],
        [bodyView.leadingAnchor constraintEqualToAnchor:container.leadingAnchor],
        [bodyView.trailingAnchor constraintEqualToAnchor:container.trailingAnchor],

        [botDivider.topAnchor constraintEqualToAnchor:bodyView.bottomAnchor],
        [botDivider.leadingAnchor constraintEqualToAnchor:container.leadingAnchor],
        [botDivider.trailingAnchor constraintEqualToAnchor:container.trailingAnchor],
        [botDivider.heightAnchor constraintEqualToConstant:hairline],

        [footerButton.topAnchor constraintEqualToAnchor:botDivider.bottomAnchor],
        [footerButton.leadingAnchor constraintEqualToAnchor:container.leadingAnchor],
        [footerButton.trailingAnchor constraintEqualToAnchor:container.trailingAnchor],
        [footerButton.bottomAnchor constraintEqualToAnchor:container.bottomAnchor],
        [footerButton.heightAnchor constraintEqualToConstant:48.0],
    ]];

    if (self.followsInterfaceStyle) {
        [NSLayoutConstraint activateConstraints:@[
            [card.topAnchor constraintGreaterThanOrEqualToAnchor:safe.topAnchor constant:8.0],
            [card.bottomAnchor constraintLessThanOrEqualToAnchor:safe.bottomAnchor constant:-8.0],
        ]];
    }
    [host addSubview:self];
    [self layoutIfNeeded];
    return container;
}

- (void)presentAnimated {
    UIView *host = self.superview;
    if (KyoTokReduceMotion()) {
        self.cardView.alpha = 0.0;
        UIViewPropertyAnimator *anim = [[UIViewPropertyAnimator alloc] initWithDuration:0.15 curve:UIViewAnimationCurveEaseOut animations:^{
            self.dimView.alpha = 1.0;
            self.cardView.alpha = 1.0;
        }];
        self.activeAnimator = anim;
        [anim startAnimation];
        return;
    }
    self.cardView.alpha = 0.0;
    self.cardView.transform = KyoTokAnchoredStartTransform(self.sourceView, self.cardView, host, 0.92, 0.30);
    UIViewPropertyAnimator *anim =
        [[UIViewPropertyAnimator alloc] initWithDuration:0.0
                                        timingParameters:KyoTokSpringTiming(0.88, 0.24)];
    [anim addAnimations:^{
        self.dimView.alpha = 1.0;
        self.cardView.alpha = 1.0;
        self.cardView.transform = CGAffineTransformIdentity;
    }];
    self.activeAnimator = anim;
    [anim startAnimation];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    if (self.followsInterfaceStyle) {
        self.cardView.layer.borderColor = [UIColor.separatorColor resolvedColorWithTraitCollection:self.traitCollection].CGColor;
    }
}

- (void)dismiss {
    [self dismissWithCompletion:nil];
}

- (void)dismissWithCompletion:(dispatch_block_t)completion {
    if (self.dismissing) return;
    self.dismissing = YES;
    if (self.activeAnimator) {
        [self.activeAnimator stopAnimation:YES];
        self.activeAnimator = nil;
    }
    if (KyoTokReduceMotion()) {
        [UIView animateWithDuration:0.13 animations:^{
            self.dimView.alpha = 0.0;
            self.cardView.alpha = 0.0;
        } completion:^(BOOL finished) {
            [self removeFromSuperview];
            if (completion) completion();
        }];
        return;
    }
    CGAffineTransform exitT = KyoTokAnchoredStartTransform(self.sourceView, self.cardView, self.superview, 0.94, 0.22);
    UIViewPropertyAnimator *anim =
        [[UIViewPropertyAnimator alloc] initWithDuration:0.0
                                        timingParameters:KyoTokSpringTiming(0.96, 0.20)];
    [anim addAnimations:^{
        self.dimView.alpha = 0.0;
        self.cardView.alpha = 0.0;
        self.cardView.transform = exitT;
    }];
    [anim addCompletion:^(UIViewAnimatingPosition finalPosition) {
        [self removeFromSuperview];
        if (completion) completion();
    }];
    self.activeAnimator = anim;
    [anim startAnimation];
}

@end


#pragma mark - Quick settings picker

@interface KyoTokQuickPickerRow : UIControl
@property (nonatomic, strong) KyoTokSettingItem *item;
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UIImageView *checkView;
@property (nonatomic, strong) UIView *separatorView;
- (instancetype)initWithItem:(KyoTokSettingItem *)item showSeparator:(BOOL)showSeparator;
- (void)updateSelected:(BOOL)selected dimmed:(BOOL)dimmed;
@end

@implementation KyoTokQuickPickerRow

- (instancetype)initWithItem:(KyoTokSettingItem *)item showSeparator:(BOOL)showSeparator {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    _item = item;
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = item.title;
    self.accessibilityHint = item.subtitle;
    self.accessibilityTraits = UIAccessibilityTraitButton;

    UIImageSymbolConfiguration *iconConfig =
        [UIImageSymbolConfiguration configurationWithPointSize:15.5 weight:UIImageSymbolWeightRegular];
    _iconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:item.symbol
                                                           withConfiguration:iconConfig]];
    _iconView.contentMode = UIViewContentModeScaleAspectFit;
    _iconView.userInteractionEnabled = NO;
    _iconView.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_iconView];

    UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    titleLabel.text = item.title;
    titleLabel.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium];
    titleLabel.textColor = KyoTokTextPrimary();
    titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;

    UILabel *subtitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    subtitleLabel.text = item.subtitle;
    subtitleLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightRegular];
    subtitleLabel.textColor = KyoTokTextSecondary();
    subtitleLabel.lineBreakMode = NSLineBreakByTruncatingTail;

    UIStackView *textStack = [[UIStackView alloc] initWithArrangedSubviews:@[ titleLabel, subtitleLabel ]];
    textStack.axis = UILayoutConstraintAxisVertical;
    textStack.spacing = 1.5;
    textStack.userInteractionEnabled = NO;
    textStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:textStack];

    _checkView = [[UIImageView alloc] initWithFrame:CGRectZero];
    _checkView.contentMode = UIViewContentModeScaleAspectFit;
    _checkView.userInteractionEnabled = NO;
    _checkView.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_checkView];

    _separatorView = [[UIView alloc] initWithFrame:CGRectZero];
    _separatorView.backgroundColor = KyoTokHairlineColor();
    _separatorView.hidden = !showSeparator;
    _separatorView.userInteractionEnabled = NO;
    _separatorView.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_separatorView];

    CGFloat hairline = KyoTokHairline();
    [NSLayoutConstraint activateConstraints:@[
        [self.heightAnchor constraintEqualToConstant:48.0],

        [_iconView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:KyoTokSpaceLG],
        [_iconView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_iconView.widthAnchor constraintEqualToConstant:20.0],
        [_iconView.heightAnchor constraintEqualToConstant:20.0],

        [textStack.leadingAnchor constraintEqualToAnchor:_iconView.trailingAnchor constant:KyoTokSpaceMD],
        [textStack.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [textStack.trailingAnchor constraintLessThanOrEqualToAnchor:_checkView.leadingAnchor constant:-KyoTokSpaceSM],

        [_checkView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-KyoTokSpaceLG],
        [_checkView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_checkView.widthAnchor constraintEqualToConstant:20.0],
        [_checkView.heightAnchor constraintEqualToConstant:20.0],

        [_separatorView.leadingAnchor constraintEqualToAnchor:textStack.leadingAnchor],
        [_separatorView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [_separatorView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [_separatorView.heightAnchor constraintEqualToConstant:hairline],
    ]];
    return self;
}

- (void)updateSelected:(BOOL)selected dimmed:(BOOL)dimmed {
    UIColor *accent = KyoTokAccentColor();
    UIImageSymbolConfiguration *checkConfig =
        [UIImageSymbolConfiguration configurationWithPointSize:18.0 weight:UIImageSymbolWeightMedium];
    self.iconView.tintColor = selected ? accent : KyoTokTextSecondary();
    self.checkView.image = [UIImage systemImageNamed:(selected ? @"checkmark.circle.fill" : @"circle")
                                   withConfiguration:checkConfig];
    self.checkView.tintColor = selected ? accent : [UIColor colorWithWhite:1.0 alpha:0.28];
    self.accessibilityValue = selected ? KyoTokL(@"Добавлено", @"Added") : KyoTokL(@"Не добавлено", @"Not added");
    self.alpha = dimmed ? 0.38 : 1.0;
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    self.backgroundColor = highlighted ? KyoTokSurfacePressedFill() : [UIColor clearColor];
}

@end


@interface KyoTokQuickPicker ()
@property (nonatomic, strong) NSMutableArray<NSString *> *selectedIDs;
@property (nonatomic, strong) NSMutableArray<KyoTokQuickPickerRow *> *rows;
@property (nonatomic, strong) UILabel *counterLabel;
@property (nonatomic, copy) void (^onChange)(NSArray<NSString *> *selectedIDs);
+ (instancetype)presentInView:(UIView *)host
                   fromSource:(UIView *)sourceView
                  selectedIDs:(NSArray<NSString *> *)selectedIDs
                     onChange:(void (^)(NSArray<NSString *> *selectedIDs))onChange;
@end

@implementation KyoTokQuickPicker

+ (instancetype)presentInView:(UIView *)host
                   fromSource:(UIView *)sourceView
                  selectedIDs:(NSArray<NSString *> *)selectedIDs
                     onChange:(void (^)(NSArray<NSString *> *selectedIDs))onChange {
    KyoTokQuickPicker *picker = [KyoTokQuickPicker new];
    picker.selectedIDs = [NSMutableArray arrayWithArray:selectedIDs ?: @[]];
    picker.rows = [NSMutableArray array];
    picker.onChange = onChange;

    KyoTokScrollView *listScroll = [[KyoTokScrollView alloc] initWithFrame:CGRectZero];
    listScroll.showsVerticalScrollIndicator = YES;
    listScroll.alwaysBounceVertical = NO;
    listScroll.delaysContentTouches = YES;
    listScroll.canCancelContentTouches = YES;

    UIStackView *listStack = [[UIStackView alloc] initWithFrame:CGRectZero];
    listStack.axis = UILayoutConstraintAxisVertical;
    listStack.spacing = 0.0;
    listStack.translatesAutoresizingMaskIntoConstraints = NO;
    [listScroll addSubview:listStack];

    NSArray<KyoTokSettingItem *> *catalog = [KyoTokSettings allItems];
    for (NSUInteger i = 0; i < catalog.count; i++) {
        KyoTokQuickPickerRow *row =
            [[KyoTokQuickPickerRow alloc] initWithItem:catalog[i]
                                         showSeparator:(i + 1 < catalog.count)];
        row.tag = (NSInteger)i;
        [row addTarget:picker action:@selector(handleRowTap:) forControlEvents:UIControlEventTouchUpInside];
        [picker.rows addObject:row];
        [listStack addArrangedSubview:row];
    }

    [NSLayoutConstraint activateConstraints:@[
        [listStack.topAnchor constraintEqualToAnchor:listScroll.contentLayoutGuide.topAnchor],
        [listStack.leadingAnchor constraintEqualToAnchor:listScroll.contentLayoutGuide.leadingAnchor],
        [listStack.trailingAnchor constraintEqualToAnchor:listScroll.contentLayoutGuide.trailingAnchor],
        [listStack.bottomAnchor constraintEqualToAnchor:listScroll.contentLayoutGuide.bottomAnchor],
        [listStack.widthAnchor constraintEqualToAnchor:listScroll.frameLayoutGuide.widthAnchor],
    ]];

    CGFloat listHeight = MIN((CGFloat)catalog.count * 48.0, MAX(220.0, host.bounds.size.height * 0.50));
    UILabel *counter = nil;
    [picker setupShellInView:host
                  fromSource:sourceView
                       title:KyoTokL(@"Быстрые настройки", @"Quick Settings")
                trailingText:@""
                 trailingOut:&counter
                   footerBtn:KyoTokL(@"Готово", @"Done")
                  footerTint:KyoTokAccentColor()
                  bodyHeight:listHeight
                     content:listScroll];
    picker.counterLabel = counter;
    [picker refreshSelectionUI];
    [picker presentAnimated];
    return picker;
}

- (void)refreshSelectionUI {
    BOOL atLimit = self.selectedIDs.count >= KyoTokMaxQuickSettings;
    self.counterLabel.text = [NSString stringWithFormat:@"%lu/%lu",
                              (unsigned long)self.selectedIDs.count,
                              (unsigned long)KyoTokMaxQuickSettings];
    for (KyoTokQuickPickerRow *row in self.rows) {
        BOOL selected = [self.selectedIDs containsObject:row.item.identifier];
        [row updateSelected:selected dimmed:(atLimit && !selected)];
    }
}

- (void)handleRowTap:(KyoTokQuickPickerRow *)sender {
    NSString *identifier = sender.item.identifier;
    if ([self.selectedIDs containsObject:identifier]) {
        [self.selectedIDs removeObject:identifier];
        UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
        [haptic impactOccurred];
    } else if (self.selectedIDs.count < KyoTokMaxQuickSettings) {
        [self.selectedIDs addObject:identifier];
        UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
        [haptic impactOccurred];
    } else {
        UINotificationFeedbackGenerator *haptic = [UINotificationFeedbackGenerator new];
        [haptic notificationOccurred:UINotificationFeedbackTypeWarning];
        return;
    }
    [self refreshSelectionUI];
    if (self.onChange) {
        self.onChange([self.selectedIDs copy]);
    }
}

@end


#pragma mark - Region picker

@interface KyoTokRegionPicker ()
@property (nonatomic, copy) NSString *selectedCode;
@property (nonatomic, copy) void (^onSelect)(NSString *code);
+ (instancetype)presentInView:(UIView *)host
                   fromSource:(UIView *)sourceView
                 selectedCode:(NSString *)selectedCode
                     onSelect:(void (^)(NSString *code))onSelect;
@end

@implementation KyoTokRegionPicker

+ (instancetype)presentInView:(UIView *)host
                   fromSource:(UIView *)sourceView
                 selectedCode:(NSString *)selectedCode
                     onSelect:(void (^)(NSString *code))onSelect {
    KyoTokRegionPicker *picker = [KyoTokRegionPicker new];
    picker.selectedCode = selectedCode ?: @"";
    picker.onSelect = onSelect;

    KyoTokScrollView *listScroll = [[KyoTokScrollView alloc] initWithFrame:CGRectZero];
    listScroll.showsVerticalScrollIndicator = YES;
    listScroll.alwaysBounceVertical = NO;
    listScroll.delaysContentTouches = YES;
    listScroll.canCancelContentTouches = YES;

    UIStackView *listStack = [[UIStackView alloc] initWithFrame:CGRectZero];
    listStack.axis = UILayoutConstraintAxisVertical;
    listStack.spacing = 0.0;
    listStack.translatesAutoresizingMaskIntoConstraints = NO;
    [listScroll addSubview:listStack];

    CGFloat hairline = KyoTokHairline();
    UIColor *accent = KyoTokAccentColor();
    UIImageSymbolConfiguration *checkCfg =
        [UIImageSymbolConfiguration configurationWithPointSize:18.0 weight:UIImageSymbolWeightMedium];
    NSArray<KyoTokRegionOption *> *regions = [KyoTokSettings allRegions];

    for (NSUInteger i = 0; i < regions.count; i++) {
        KyoTokRegionOption *region = regions[i];
        BOOL selected = ([region.code caseInsensitiveCompare:picker.selectedCode] == NSOrderedSame);

        UIControl *row = [[UIControl alloc] initWithFrame:CGRectZero];
        row.tag = (NSInteger)i;
        row.isAccessibilityElement = YES;
        row.accessibilityLabel = region.name;
        row.accessibilityValue = selected ? KyoTokL(@"Выбрано", @"Selected") : nil;
        row.accessibilityTraits = UIAccessibilityTraitButton;
        row.translatesAutoresizingMaskIntoConstraints = NO;
        [row addTarget:picker action:@selector(handleRegionRowTap:) forControlEvents:UIControlEventTouchUpInside];

        UILabel *codeLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        codeLabel.text = region.code.length > 0 ? region.code : @"—";
        codeLabel.font = [UIFont monospacedSystemFontOfSize:11.5 weight:UIFontWeightSemibold];
        codeLabel.textColor = selected ? KyoTokInkOnAccent(accent) : KyoTokTextSecondary();
        codeLabel.textAlignment = NSTextAlignmentCenter;
        codeLabel.backgroundColor = selected ? accent : [UIColor colorWithWhite:1.0 alpha:0.08];
        codeLabel.layer.cornerCurve = kCACornerCurveContinuous;
        codeLabel.layer.cornerRadius = 6.0;
        codeLabel.clipsToBounds = YES;
        codeLabel.userInteractionEnabled = NO;
        codeLabel.translatesAutoresizingMaskIntoConstraints = NO;

        UILabel *nameLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        nameLabel.text = region.name;
        nameLabel.font = [UIFont systemFontOfSize:14.5 weight:(selected ? UIFontWeightSemibold : UIFontWeightRegular)];
        nameLabel.textColor = selected ? KyoTokTextPrimary() : [UIColor colorWithWhite:1.0 alpha:0.86];
        nameLabel.userInteractionEnabled = NO;
        nameLabel.translatesAutoresizingMaskIntoConstraints = NO;

        UIImageView *checkView = [[UIImageView alloc] initWithFrame:CGRectZero];
        checkView.image = [UIImage systemImageNamed:(selected ? @"checkmark.circle.fill" : @"circle")
                                  withConfiguration:checkCfg];
        checkView.tintColor = selected ? accent : [UIColor colorWithWhite:1.0 alpha:0.24];
        checkView.contentMode = UIViewContentModeScaleAspectFit;
        checkView.userInteractionEnabled = NO;
        checkView.translatesAutoresizingMaskIntoConstraints = NO;

        [row addSubview:codeLabel];
        [row addSubview:nameLabel];
        [row addSubview:checkView];

        NSMutableArray<NSLayoutConstraint *> *rowConstraints = [NSMutableArray arrayWithArray:@[
            [row.heightAnchor constraintEqualToConstant:44.0],
            [codeLabel.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:KyoTokSpaceLG],
            [codeLabel.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
            [codeLabel.widthAnchor constraintEqualToConstant:30.0],
            [codeLabel.heightAnchor constraintEqualToConstant:22.0],
            [nameLabel.leadingAnchor constraintEqualToAnchor:codeLabel.trailingAnchor constant:KyoTokSpaceMD],
            [nameLabel.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
            [nameLabel.trailingAnchor constraintLessThanOrEqualToAnchor:checkView.leadingAnchor constant:-KyoTokSpaceSM],
            [checkView.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-KyoTokSpaceLG],
            [checkView.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
            [checkView.widthAnchor constraintEqualToConstant:20.0],
            [checkView.heightAnchor constraintEqualToConstant:20.0],
        ]];

        if (i + 1 < regions.count) {
            UIView *sep = [[UIView alloc] initWithFrame:CGRectZero];
            sep.backgroundColor = KyoTokHairlineColor();
            sep.userInteractionEnabled = NO;
            sep.translatesAutoresizingMaskIntoConstraints = NO;
            [row addSubview:sep];
            [rowConstraints addObjectsFromArray:@[
                [sep.leadingAnchor constraintEqualToAnchor:nameLabel.leadingAnchor],
                [sep.trailingAnchor constraintEqualToAnchor:row.trailingAnchor],
                [sep.bottomAnchor constraintEqualToAnchor:row.bottomAnchor],
                [sep.heightAnchor constraintEqualToConstant:hairline],
            ]];
        }
        [NSLayoutConstraint activateConstraints:rowConstraints];
        [listStack addArrangedSubview:row];
    }

    [NSLayoutConstraint activateConstraints:@[
        [listStack.topAnchor constraintEqualToAnchor:listScroll.contentLayoutGuide.topAnchor],
        [listStack.leadingAnchor constraintEqualToAnchor:listScroll.contentLayoutGuide.leadingAnchor],
        [listStack.trailingAnchor constraintEqualToAnchor:listScroll.contentLayoutGuide.trailingAnchor],
        [listStack.bottomAnchor constraintEqualToAnchor:listScroll.contentLayoutGuide.bottomAnchor],
        [listStack.widthAnchor constraintEqualToAnchor:listScroll.frameLayoutGuide.widthAnchor],
    ]];

    CGFloat listHeight = MIN((CGFloat)regions.count * 44.0, MAX(220.0, host.bounds.size.height * 0.50));
    [picker setupShellInView:host
                  fromSource:sourceView
                       title:KyoTokL(@"Регион ленты", @"Feed Region")
                trailingText:nil
                 trailingOut:nil
                   footerBtn:KyoTokL(@"Закрыть", @"Close")
                  footerTint:KyoTokTextSecondary()
                  bodyHeight:listHeight
                     content:listScroll];
    [picker presentAnimated];
    return picker;
}

- (void)handleRegionRowTap:(UIControl *)sender {
    NSArray<KyoTokRegionOption *> *regions = [KyoTokSettings allRegions];
    if (sender.tag >= 0 && sender.tag < (NSInteger)regions.count) {
        UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
        [haptic impactOccurred];
        if (self.onSelect) {
            self.onSelect(regions[(NSUInteger)sender.tag].code);
        }
    }
    [self dismiss];
}

@end


#pragma mark - Streak sticker & emoji picker

static NSCache<NSString *, UIImage *> *KyoTokStreakThumbCache(void) {
    static NSCache<NSString *, UIImage *> *cache;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cache = [NSCache new];
        cache.countLimit = 96;
    });
    return cache;
}

@interface KyoTokStreakStickerPicker ()
@property (nonatomic, strong) UIButton *fireChipButton;
@property (nonatomic, strong) UIButton *customChipButton;
@property (nonatomic, strong) UIStackView *gridStack;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) NSArray<NSDictionary *> *stickers;
@property (nonatomic, copy) void (^onChange)(void);
@end

@implementation KyoTokStreakStickerPicker

+ (instancetype)presentInView:(UIView *)host
                   fromSource:(UIView *)sourceView
                     onChange:(void (^)(void))onChange {
    KyoTokStreakStickerPicker *picker = [KyoTokStreakStickerPicker new];
    picker.onChange = onChange;
    picker.stickers = @[];

    UIView *body = [[UIView alloc] initWithFrame:CGRectZero];

    UIStackView *chips = [[UIStackView alloc] initWithFrame:CGRectZero];
    chips.axis = UILayoutConstraintAxisHorizontal;
    chips.spacing = 8.0;
    chips.distribution = UIStackViewDistributionFillEqually;
    chips.translatesAutoresizingMaskIntoConstraints = NO;

    KyoTokSpringButton *fireBtn = [KyoTokSpringButton buttonWithType:UIButtonTypeCustom];
    fireBtn.layer.cornerCurve = kCACornerCurveContinuous;
    fireBtn.layer.cornerRadius = 11.0;
    [fireBtn setTitle:KyoTokL(@"🔥 Огонь", @"🔥 Fire") forState:UIControlStateNormal];
    fireBtn.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightSemibold];
    [fireBtn.heightAnchor constraintEqualToConstant:36.0].active = YES;
    [fireBtn addTarget:picker action:@selector(handleFireTap) forControlEvents:UIControlEventTouchUpInside];
    picker.fireChipButton = fireBtn;

    KyoTokSpringButton *customBtn = [KyoTokSpringButton buttonWithType:UIButtonTypeCustom];
    customBtn.layer.cornerCurve = kCACornerCurveContinuous;
    customBtn.layer.cornerRadius = 11.0;
    [customBtn setTitle:KyoTokL(@"Свой текст…", @"Custom text…") forState:UIControlStateNormal];
    customBtn.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightSemibold];
    [customBtn.heightAnchor constraintEqualToConstant:36.0].active = YES;
    [customBtn addTarget:picker action:@selector(handleCustomTextTap) forControlEvents:UIControlEventTouchUpInside];
    picker.customChipButton = customBtn;

    [chips addArrangedSubview:fireBtn];
    [chips addArrangedSubview:customBtn];
    [body addSubview:chips];

    UILabel *sectionLbl = [[UILabel alloc] initWithFrame:CGRectZero];
    sectionLbl.text = KyoTokL(@"Стикеры TikTok (избранные и недавние)", @"TikTok Stickers (favorites & recent)");
    sectionLbl.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
    sectionLbl.textColor = KyoTokTextSecondary();
    sectionLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [body addSubview:sectionLbl];

    KyoTokScrollView *scroll = [[KyoTokScrollView alloc] initWithFrame:CGRectZero];
    scroll.showsVerticalScrollIndicator = YES;
    scroll.alwaysBounceVertical = YES;
    scroll.delaysContentTouches = YES;
    scroll.canCancelContentTouches = YES;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [body addSubview:scroll];

    UIStackView *gridStack = [[UIStackView alloc] initWithFrame:CGRectZero];
    gridStack.axis = UILayoutConstraintAxisVertical;
    gridStack.spacing = 8.0;
    gridStack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:gridStack];
    picker.gridStack = gridStack;

    UILabel *statusLbl = [[UILabel alloc] initWithFrame:CGRectZero];
    statusLbl.text = KyoTokL(@"Загрузка стикеров…", @"Loading stickers…");
    statusLbl.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightRegular];
    statusLbl.textColor = KyoTokTextMuted();
    statusLbl.textAlignment = NSTextAlignmentCenter;
    statusLbl.numberOfLines = 0;
    statusLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [body addSubview:statusLbl];
    picker.statusLabel = statusLbl;

    [NSLayoutConstraint activateConstraints:@[
        [chips.topAnchor constraintEqualToAnchor:body.topAnchor constant:12.0],
        [chips.leadingAnchor constraintEqualToAnchor:body.leadingAnchor constant:KyoTokSpaceLG],
        [chips.trailingAnchor constraintEqualToAnchor:body.trailingAnchor constant:-KyoTokSpaceLG],

        [sectionLbl.topAnchor constraintEqualToAnchor:chips.bottomAnchor constant:14.0],
        [sectionLbl.leadingAnchor constraintEqualToAnchor:body.leadingAnchor constant:KyoTokSpaceLG],
        [sectionLbl.trailingAnchor constraintEqualToAnchor:body.trailingAnchor constant:-KyoTokSpaceLG],

        [scroll.topAnchor constraintEqualToAnchor:sectionLbl.bottomAnchor constant:8.0],
        [scroll.leadingAnchor constraintEqualToAnchor:body.leadingAnchor constant:KyoTokSpaceLG],
        [scroll.trailingAnchor constraintEqualToAnchor:body.trailingAnchor constant:-KyoTokSpaceLG],
        [scroll.bottomAnchor constraintEqualToAnchor:body.bottomAnchor constant:-10.0],

        [gridStack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],
        [gridStack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor],
        [gridStack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor],
        [gridStack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor],
        [gridStack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor],

        [statusLbl.centerXAnchor constraintEqualToAnchor:scroll.centerXAnchor],
        [statusLbl.centerYAnchor constraintEqualToAnchor:scroll.centerYAnchor],
        [statusLbl.leadingAnchor constraintGreaterThanOrEqualToAnchor:scroll.leadingAnchor constant:12.0],
        [statusLbl.trailingAnchor constraintLessThanOrEqualToAnchor:scroll.trailingAnchor constant:-12.0],
    ]];

    CGFloat bodyHeight = MIN(320.0, MAX(250.0, host.bounds.size.height * 0.44));
    [picker setupShellInView:host
                  fromSource:sourceView
                       title:KyoTokL(@"Стик для огоньков", @"Streak Sticker")
                trailingText:nil
                 trailingOut:nil
                   footerBtn:KyoTokL(@"Готово", @"Done")
                  footerTint:KyoTokAccentColor()
                  bodyHeight:bodyHeight
                     content:body];
    [picker refreshChipAppearance];
    [picker presentAnimated];

    __weak KyoTokStreakStickerPicker *weakPicker = picker;
    KyoTokLoadUserStickers(^(NSArray<NSDictionary *> *items) {
        KyoTokStreakStickerPicker *strongPicker = weakPicker;
        if (!strongPicker) return;
        strongPicker.stickers = items ?: @[];
        [strongPicker rebuildStickerGrid];
    });
    return picker;
}

- (void)refreshChipAppearance {
    UIColor *accent = KyoTokAccentColor();
    BOOL isEmojiMode = [[KyoTokSettings streakMode] isEqualToString:@"emoji"];
    NSString *emoji = [KyoTokSettings streakEmoji];
    BOOL isDefaultFire = isEmojiMode && [emoji isEqualToString:@"🔥"];
    BOOL isCustomText = isEmojiMode && !isDefaultFire;

    self.fireChipButton.backgroundColor = isDefaultFire ? accent : [UIColor colorWithWhite:1.0 alpha:0.08];
    [self.fireChipButton setTitleColor:(isDefaultFire ? KyoTokInkOnAccent(accent) : KyoTokTextPrimary())
                              forState:UIControlStateNormal];

    self.customChipButton.backgroundColor = isCustomText ? accent : [UIColor colorWithWhite:1.0 alpha:0.08];
    [self.customChipButton setTitleColor:(isCustomText ? KyoTokInkOnAccent(accent) : KyoTokTextPrimary())
                                forState:UIControlStateNormal];
    NSString *customLabel = isCustomText ? [NSString stringWithFormat:@"%@", emoji] : KyoTokL(@"Свой текст…", @"Custom text…");
    [self.customChipButton setTitle:customLabel forState:UIControlStateNormal];
}

- (void)rebuildStickerGrid {
    for (UIView *sub in self.gridStack.arrangedSubviews.copy) {
        [self.gridStack removeArrangedSubview:sub];
        [sub removeFromSuperview];
    }

    if (self.stickers.count == 0) {
        self.statusLabel.hidden = NO;
        self.statusLabel.text = KyoTokL(@"Открой стикеры в любом чате TikTok один раз, чтобы они появились здесь.\nПока будет отправляться выбранный эмодзи/текст.",
                                        @"Open stickers in any TikTok chat once so they appear here.\nFor now, your selected fire or text will be sent.");
        return;
    }
    self.statusLabel.hidden = YES;

    BOOL isStickerMode = [[KyoTokSettings streakMode] isEqualToString:@"sticker"];
    NSString *activeID = isStickerMode ? [KyoTokSettings streakStickerID] : @"";
    UIColor *accent = KyoTokAccentColor();
    const NSUInteger cols = 4;

    for (NSUInteger rowStart = 0; rowStart < self.stickers.count; rowStart += cols) {
        UIStackView *row = [[UIStackView alloc] initWithFrame:CGRectZero];
        row.axis = UILayoutConstraintAxisHorizontal;
        row.spacing = 8.0;
        row.distribution = UIStackViewDistributionFillEqually;

        for (NSUInteger c = 0; c < cols; c++) {
            NSUInteger idx = rowStart + c;
            if (idx >= self.stickers.count) {
                [row addArrangedSubview:[[UIView alloc] initWithFrame:CGRectZero]];
                continue;
            }
            NSDictionary *info = self.stickers[idx];
            NSString *sid = info[@"id"] ?: @"";
            NSString *name = info[@"name"] ?: KyoTokL(@"Стикер", @"Sticker");
            NSString *urlStr = info[@"url"] ?: @"";
            BOOL selected = isStickerMode && sid.length > 0 && [sid isEqualToString:activeID];

            KyoTokSpringControl *tile = [[KyoTokSpringControl alloc] initWithFrame:CGRectZero];
            tile.tag = (NSInteger)idx;
            tile.layer.cornerCurve = kCACornerCurveContinuous;
            tile.layer.cornerRadius = 12.0;
            tile.backgroundColor = selected ? [accent colorWithAlphaComponent:0.22]
                                            : [UIColor colorWithWhite:1.0 alpha:0.06];
            tile.layer.borderWidth = selected ? 1.5 : 0.0;
            tile.layer.borderColor = selected ? accent.CGColor : nil;
            tile.isAccessibilityElement = YES;
            tile.accessibilityLabel = name;
            tile.accessibilityValue = selected ? KyoTokL(@"Выбран", @"Selected") : nil;
            tile.accessibilityTraits = UIAccessibilityTraitButton;
            [tile.heightAnchor constraintEqualToConstant:68.0].active = YES;
            [tile addTarget:self action:@selector(handleStickerTileTap:) forControlEvents:UIControlEventTouchUpInside];

            UIImageView *imgView = [[UIImageView alloc] initWithFrame:CGRectZero];
            imgView.contentMode = UIViewContentModeScaleAspectFit;
            imgView.userInteractionEnabled = NO;
            imgView.translatesAutoresizingMaskIntoConstraints = NO;
            [tile addSubview:imgView];

            [NSLayoutConstraint activateConstraints:@[
                [imgView.topAnchor constraintEqualToAnchor:tile.topAnchor constant:7.0],
                [imgView.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor constant:-7.0],
                [imgView.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:7.0],
                [imgView.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-7.0],
            ]];

            if (urlStr.length > 0) {
                UIImage *cached = [KyoTokStreakThumbCache() objectForKey:urlStr];
                if (cached) {
                    imgView.image = cached;
                } else {
                    NSURL *url = [NSURL URLWithString:urlStr];
                    if (url) {
                        NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
                        NSString *ver = NSBundle.mainBundle.infoDictionary[@"CFBundleShortVersionString"] ?: @"48.3.0";
                        [req setValue:[NSString stringWithFormat:@"com.zhiliaoapp.musically/%@ (iPhone; iOS %@; Scale/3.00)",
                                       ver, UIDevice.currentDevice.systemVersion]
                   forHTTPHeaderField:@"User-Agent"];
                        __weak UIImageView *weakIV = imgView;
                        NSURLSessionDataTask *task =
                            [NSURLSession.sharedSession dataTaskWithRequest:req
                                                          completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
                                if (!data || err) return;
                                UIImage *decoded = [UIImage imageWithData:data];
                                if (!decoded) return;
                                [KyoTokStreakThumbCache() setObject:decoded forKey:urlStr];
                                dispatch_async(dispatch_get_main_queue(), ^{
                                    UIImageView *iv = weakIV;
                                    if (iv) iv.image = decoded;
                                });
                            }];
                        [task resume];
                    }
                }
            } else {
                UIImageSymbolConfiguration *symCfg =
                    [UIImageSymbolConfiguration configurationWithPointSize:20.0 weight:UIImageSymbolWeightRegular];
                imgView.image = [UIImage systemImageNamed:@"face.smiling" withConfiguration:symCfg];
                imgView.tintColor = KyoTokTextSecondary();
            }

            if (selected) {
                UIView *badge = [[UIView alloc] initWithFrame:CGRectZero];
                badge.userInteractionEnabled = NO;
                badge.backgroundColor = accent;
                badge.layer.cornerRadius = 8.0;
                badge.translatesAutoresizingMaskIntoConstraints = NO;
                UIImageSymbolConfiguration *chkCfg =
                    [UIImageSymbolConfiguration configurationWithPointSize:8.5 weight:UIImageSymbolWeightBold];
                UIImageView *chk = [[UIImageView alloc]
                    initWithImage:[UIImage systemImageNamed:@"checkmark" withConfiguration:chkCfg]];
                chk.tintColor = KyoTokInkOnAccent(accent);
                chk.translatesAutoresizingMaskIntoConstraints = NO;
                [badge addSubview:chk];
                [tile addSubview:badge];
                [NSLayoutConstraint activateConstraints:@[
                    [badge.widthAnchor constraintEqualToConstant:16.0],
                    [badge.heightAnchor constraintEqualToConstant:16.0],
                    [badge.topAnchor constraintEqualToAnchor:tile.topAnchor constant:4.0],
                    [badge.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-4.0],
                    [chk.centerXAnchor constraintEqualToAnchor:badge.centerXAnchor],
                    [chk.centerYAnchor constraintEqualToAnchor:badge.centerYAnchor],
                ]];
            }

            [row addArrangedSubview:tile];
        }
        [self.gridStack addArrangedSubview:row];
    }
}

- (void)handleFireTap {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h impactOccurred];
    [KyoTokSettings setStreakEmoji:@"🔥"];
    [KyoTokSettings setStreakMode:@"emoji"];
    [self refreshChipAppearance];
    [self rebuildStickerGrid];
    if (self.onChange) self.onChange();
}

- (void)handleCustomTextTap {
    UIViewController *presenter = self.window.rootViewController;
    while (presenter.presentedViewController && !presenter.presentedViewController.isBeingDismissed) {
        presenter = presenter.presentedViewController;
    }
    if (!presenter) return;

    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:KyoTokL(@"Текст или эмодзи для огоньков", @"Streak Text or Emoji")
                                            message:KyoTokL(@"Отправляется раз в день каждому чату с активным огоньком.", @"Sent once per day to each chat with an active streak.")
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"🔥";
        tf.text = [KyoTokSettings streakEmoji];
        tf.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Отмена", @"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    __weak KyoTokStreakStickerPicker *weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Сохранить", @"Save")
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        NSString *val = alert.textFields.firstObject.text ?: @"🔥";
        [KyoTokSettings setStreakEmoji:val];
        [KyoTokSettings setStreakMode:@"emoji"];
        KyoTokStreakStickerPicker *s = weakSelf;
        if (s) {
            [s refreshChipAppearance];
            [s rebuildStickerGrid];
            if (s.onChange) s.onChange();
        }
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)handleStickerTileTap:(UIControl *)sender {
    if (sender.tag < 0 || sender.tag >= (NSInteger)self.stickers.count) return;
    NSDictionary *info = self.stickers[(NSUInteger)sender.tag];
    NSString *sid = info[@"id"] ?: @"";
    if (!sid.length) return;
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h impactOccurred];
    [KyoTokSettings setStreakStickerName:(info[@"name"] ?: KyoTokL(@"Стикер", @"Sticker"))];
    [KyoTokSettings setStreakStickerURL:(info[@"url"] ?: @"")];
    [KyoTokSettings setStreakStickerID:sid];
    [KyoTokSettings setStreakMode:@"sticker"];
    [self refreshChipAppearance];
    [self rebuildStickerGrid];
    if (self.onChange) self.onChange();
}

@end

