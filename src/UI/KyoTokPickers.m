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
    UIView *card = nil;
    UIView *container = nil;
    if (effect) {
        UIVisualEffectView *ev = [[UIVisualEffectView alloc] initWithEffect:effect];
        ev.backgroundColor = [UIColor colorWithWhite:0.05 alpha:0.26];
        card = ev;
        container = ev.contentView;
    } else {
        UIView *solid = [[UIView alloc] initWithFrame:CGRectZero];
        solid.backgroundColor = [UIColor colorWithRed:0.11 green:0.115 blue:0.13 alpha:0.98];
        card = solid;
        container = solid;
    }
    card.layer.cornerRadius = 22.0;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.borderWidth = 0.5;
    card.layer.borderColor = KyoTokCardBorderColor().CGColor;
    card.clipsToBounds = YES;
    card.translatesAutoresizingMaskIntoConstraints = NO;
    self.cardView = card;
    [self addSubview:card];

    UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    titleLabel.text = title;
    titleLabel.font = KyoTokRoundedFont(16.0, UIFontWeightSemibold);
    titleLabel.textColor = KyoTokTextPrimary();
    titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [container addSubview:titleLabel];

    UILabel *metaLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    metaLabel.text = trailingText ?: @"";
    metaLabel.font = [UIFont monospacedDigitSystemFontOfSize:13.0 weight:UIFontWeightMedium];
    metaLabel.textColor = KyoTokTextMuted();
    metaLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [container addSubview:metaLabel];
    if (trailingOut) *trailingOut = metaLabel;

    UIView *topDivider = [[UIView alloc] initWithFrame:CGRectZero];
    topDivider.backgroundColor = KyoTokHairlineColor();
    topDivider.translatesAutoresizingMaskIntoConstraints = NO;
    [container addSubview:topDivider];

    bodyView.translatesAutoresizingMaskIntoConstraints = NO;
    [container addSubview:bodyView];

    UIView *botDivider = [[UIView alloc] initWithFrame:CGRectZero];
    botDivider.backgroundColor = KyoTokHairlineColor();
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
    CGFloat cardWidth = MIN(host.bounds.size.width - 32.0, 340.0);
    [NSLayoutConstraint activateConstraints:@[
        [card.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [card.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [card.widthAnchor constraintEqualToConstant:cardWidth],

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
        [bodyView.heightAnchor constraintEqualToConstant:bodyHeight],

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

- (void)dismiss {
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
    self.accessibilityValue = selected ? @"Добавлено" : @"Не добавлено";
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
                       title:@"Быстрые настройки"
                trailingText:@""
                 trailingOut:&counter
                   footerBtn:@"Готово"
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
        row.accessibilityValue = selected ? @"Выбрано" : nil;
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
                       title:@"Регион ленты"
                trailingText:nil
                 trailingOut:nil
                   footerBtn:@"Закрыть"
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

