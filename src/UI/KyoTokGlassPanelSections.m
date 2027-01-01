#import "KyoTokUIPrivate.h"
#import "KyoTokScreenTime.h"
#import <objc/runtime.h>

@implementation KyoTokGlassPanel (Sections)

#pragma mark - Content builders

- (void)addSpacer:(CGFloat)height {
    UIView *sp = [[UIView alloc] initWithFrame:CGRectZero];
    sp.userInteractionEnabled = NO;
    [sp.heightAnchor constraintEqualToConstant:height].active = YES;
    [self.contentStack addArrangedSubview:sp];
}

- (void)addGroupHeader:(NSString *)title {
    UIView *wrapper = [[UIView alloc] initWithFrame:CGRectZero];
    wrapper.userInteractionEnabled = NO;
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectZero];
    label.text = title;
    label.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
    label.textColor = KyoTokTextSecondary();
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.accessibilityTraits = UIAccessibilityTraitHeader;
    [wrapper addSubview:label];
    [NSLayoutConstraint activateConstraints:@[
        [label.leadingAnchor constraintEqualToAnchor:wrapper.leadingAnchor constant:14.0],
        [label.trailingAnchor constraintEqualToAnchor:wrapper.trailingAnchor constant:-14.0],
        [label.topAnchor constraintEqualToAnchor:wrapper.topAnchor],
        [label.bottomAnchor constraintEqualToAnchor:wrapper.bottomAnchor constant:-KyoTokSpaceSM],
    ]];
    [self.contentStack addArrangedSubview:wrapper];
    [self.cascadeViews addObject:wrapper];
}

- (UIView *)buildGroupCardWithViews:(NSArray<UIView *> *)rows {
    KyoTokCardView *card = [[KyoTokCardView alloc] initWithFrame:CGRectZero];
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:rows];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 0.0;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:card.topAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
    ]];
    return card;
}

- (void)addToggleCardWithItems:(NSArray<KyoTokSettingItem *> *)items {
    if (items.count == 0) return;
    NSMutableArray<UIView *> *rows = [NSMutableArray arrayWithCapacity:items.count];
    for (NSUInteger i = 0; i < items.count; i++) {
        KyoTokSettingItem *item = items[i];
        BOOL isOn = [KyoTokSettings boolForKey:item.identifier];
        KyoTokToggleRow *row = [[KyoTokToggleRow alloc] initWithItem:item
                                                                isOn:isOn
                                                       showSeparator:(i + 1 < items.count)];
        row.onToggle = ^(NSString *changedID, BOOL newValue) {
            [KyoTokSettings setBool:newValue forKey:changedID];
            os_log(OS_LOG_DEFAULT, "KyoTok toggle %{public}@ = %{public}s",
                   changedID, newValue ? "ON" : "OFF");
        };
        [rows addObject:row];
    }
    UIView *card = [self buildGroupCardWithViews:rows];
    [self.contentStack addArrangedSubview:card];
    [self.cascadeViews addObject:card];
}

- (void)addSectionGroupWithTitle:(NSString *)title sectionIDs:(NSArray<NSString *> *)sectionIDs {
    NSMutableArray<KyoTokSectionInfo *> *sections = [NSMutableArray array];
    for (NSString *sid in sectionIDs) {
        KyoTokSectionInfo *info = [KyoTokSettings sectionForID:sid];
        if (info) [sections addObject:info];
    }
    if (sections.count == 0) return;

    [self addGroupHeader:title];
    NSMutableArray<UIView *> *rows = [NSMutableArray arrayWithCapacity:sections.count];
    for (NSUInteger i = 0; i < sections.count; i++) {
        KyoTokSectionInfo *section = sections[i];
        NSArray<KyoTokSettingItem *> *secItems = [KyoTokSettings itemsForSectionID:section.identifier];
        NSUInteger activeCount = 0;
        for (KyoTokSettingItem *item in secItems) {
            if ([KyoTokSettings boolForKey:item.identifier]) activeCount++;
        }
        NSString *badge = secItems.count > 0
            ? [NSString stringWithFormat:@"%lu/%lu", (unsigned long)activeCount, (unsigned long)secItems.count]
            : nil;
        KyoTokNavRow *row = [[KyoTokNavRow alloc] initWithSymbol:section.symbol
                                                           title:section.title
                                                        subtitle:section.subtitle
                                                           value:badge
                                                     valueActive:(activeCount > 0)
                                                  trailingSymbol:@"chevron.right"
                                                   showSeparator:(i + 1 < sections.count)];
        row.accessibilityIdentifier = section.identifier;
        [row addTarget:self action:@selector(handleSectionRowTap:) forControlEvents:UIControlEventTouchUpInside];
        self.sectionRowsByID[section.identifier] = row;
        [rows addObject:row];
    }
    UIView *card = [self buildGroupCardWithViews:rows];
    [self.contentStack addArrangedSubview:card];
    [self.cascadeViews addObject:card];
}

- (void)rebuildContent {
    for (UIView *sub in self.contentStack.arrangedSubviews.copy) {
        [self.contentStack removeArrangedSubview:sub];
        [sub removeFromSuperview];
    }
    self.cascadeViews = [NSMutableArray array];
    self.sectionRowsByID = [NSMutableDictionary dictionary];

    if (self.activeSectionID != nil) {
        [self buildSectionDetailForID:self.activeSectionID];
        return;
    }

    // Banner: single rich visual moment (snowdrift + pixel pet + SF Pro Rounded wordmark).
    if (!self.bannerView) {
        self.bannerView = [[KyoTokBannerView alloc] initWithFrame:CGRectMake(0.0, 0.0, 358.0, 132.0)];
        self.bannerView.translatesAutoresizingMaskIntoConstraints = NO;
        [self.bannerView.heightAnchor constraintEqualToConstant:132.0].active = YES;
    } else {
        self.bannerView.transform = CGAffineTransformIdentity;
        self.bannerView.alpha = 1.0;
    }
    BOOL snowEnabled = [KyoTokSettings boolForKey:@"banner_snow"];
    [self.bannerView setSnowVisible:snowEnabled];
    [self.bannerView setAnimating:self.panelVisible];
    [self.contentStack addArrangedSubview:self.bannerView];
    [self.cascadeViews addObject:self.bannerView];
    [self addSpacer:KyoTokSpaceXL];

    NSArray<NSString *> *quickIDs = [KyoTokSettings quickSettingIDs];
    if (quickIDs.count > 0) {
        [self addGroupHeader:KyoTokL(@"Быстрые настройки", @"Quick Settings")];
        NSMutableArray<KyoTokSettingItem *> *quickItems = [NSMutableArray arrayWithCapacity:quickIDs.count];
        for (NSString *identifier in quickIDs) {
            KyoTokSettingItem *item = [KyoTokSettings itemForID:identifier];
            if (item) [quickItems addObject:item];
        }
        [self addToggleCardWithItems:quickItems];
        [self addSpacer:KyoTokSpaceXL];
    }

    [self addSectionGroupWithTitle:KyoTokL(@"Основное", @"Core")
                        sectionIDs:@[ @"feed", @"reposts", @"download", @"player", @"privacy" ]];
    [self addSpacer:KyoTokSpaceXL];

    [self addSectionGroupWithTitle:KyoTokL(@"Настройка", @"Customize")
                        sectionIDs:@[ @"appearance", @"system", @"experimental" ]];
    [self addSpacer:KyoTokSpaceLG];

    UILabel *footer = [[UILabel alloc] initWithFrame:CGRectZero];
    footer.text = [NSString stringWithFormat:KyoTokL(@"KyoTok %@ · TikTok %@ · %lu функций", @"KyoTok %@ · TikTok %@ · %lu features"),
                   [KyoTokSettings modVersion],
                   [KyoTokSettings tiktokVersion],
                   (unsigned long)[KyoTokSettings allItems].count];
    footer.font = [UIFont monospacedDigitSystemFontOfSize:12.0 weight:UIFontWeightRegular];
    footer.textColor = KyoTokTextMuted();
    footer.textAlignment = NSTextAlignmentCenter;
    [self.contentStack addArrangedSubview:footer];
    [self.cascadeViews addObject:footer];
}

- (void)buildSectionDetailForID:(NSString *)sectionID {
    if ([sectionID isEqualToString:@"tabbar_glass"]) {
        [self buildTabGlassConfiguratorScreen];
        return;
    }
    KyoTokSectionInfo *section = [KyoTokSettings sectionForID:sectionID];
    if (!section) return;

    UIView *headerWrap = [[UIView alloc] initWithFrame:CGRectZero];
    UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    titleLabel.text = section.title;
    titleLabel.font = KyoTokRoundedFont(26.0, UIFontWeightBold);
    titleLabel.textColor = KyoTokTextPrimary();
    titleLabel.numberOfLines = 0;
    titleLabel.accessibilityTraits = UIAccessibilityTraitHeader;

    UILabel *subtitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    subtitleLabel.text = section.subtitle;
    subtitleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightRegular];
    subtitleLabel.textColor = KyoTokTextSecondary();
    subtitleLabel.numberOfLines = 0;

    UIStackView *hdrStack = [[UIStackView alloc] initWithArrangedSubviews:@[ titleLabel, subtitleLabel ]];
    hdrStack.axis = UILayoutConstraintAxisVertical;
    hdrStack.spacing = KyoTokSpaceXS;
    hdrStack.translatesAutoresizingMaskIntoConstraints = NO;
    [headerWrap addSubview:hdrStack];
    [NSLayoutConstraint activateConstraints:@[
        [hdrStack.leadingAnchor constraintEqualToAnchor:headerWrap.leadingAnchor constant:4.0],
        [hdrStack.trailingAnchor constraintEqualToAnchor:headerWrap.trailingAnchor constant:-4.0],
        [hdrStack.topAnchor constraintEqualToAnchor:headerWrap.topAnchor],
        [hdrStack.bottomAnchor constraintEqualToAnchor:headerWrap.bottomAnchor],
    ]];
    [self.contentStack addArrangedSubview:headerWrap];
    [self addSpacer:KyoTokSpaceLG];

    NSArray<KyoTokSettingItem *> *items = [KyoTokSettings itemsForSectionID:sectionID];
    if (items.count > 0) {
        [self addToggleCardWithItems:items];
    }

    if ([sectionID isEqualToString:@"feed"]) {
        [self addSpacer:KyoTokSpaceLG];
        [self addFeedFiltersCard];
    } else if ([sectionID isEqualToString:@"player"]) {
        [self addSpacer:KyoTokSpaceLG];
        [self addSpeedSelectorCard];
    } else if ([sectionID isEqualToString:@"download"]) {
        [self addSpacer:KyoTokSpaceLG];
        KyoTokNavRow *audio = [[KyoTokNavRow alloc] initWithSymbol:@"waveform"
                                                           title:KyoTokTr(@"Экспорт звука из Файлов")
                                                        subtitle:KyoTokTr(@"M4A или MP3 из локального файла")
                                                           value:nil valueActive:NO trailingSymbol:@"chevron.right" showSeparator:NO];
        [audio addTarget:self action:@selector(handleLocalAudioTap:) forControlEvents:UIControlEventTouchUpInside];
        [self.contentStack addArrangedSubview:[self buildGroupCardWithViews:@[ audio ]]];
    } else if ([sectionID isEqualToString:@"privacy"]) {
        [self addSpacer:KyoTokSpaceLG];
        [self addVisualStreaksCard];
        [self addSpacer:KyoTokSpaceMD];
        [self addPrivacyActionsCard];
        [self addSpacer:KyoTokSpaceMD];
        KyoTokNavRow *archive = [[KyoTokNavRow alloc] initWithSymbol:@"archivebox"
                                                             title:KyoTokTr(@"Сохранённые ЛС") subtitle:nil
                                                             value:nil valueActive:NO trailingSymbol:@"chevron.right" showSeparator:YES];
        [archive addTarget:self action:@selector(handleSavedDMsTap) forControlEvents:UIControlEventTouchUpInside];
        KyoTokNavRow *clear = [[KyoTokNavRow alloc] initWithSymbol:@"trash"
                                                           title:KyoTokTr(@"Очистить копии ЛС") subtitle:nil
                                                           value:nil valueActive:NO trailingSymbol:@"chevron.right" showSeparator:NO];
        [clear addTarget:self action:@selector(handleClearSavedDMsTap) forControlEvents:UIControlEventTouchUpInside];
        [self.contentStack addArrangedSubview:[self buildGroupCardWithViews:@[ archive, clear ]]];
    } else if ([sectionID isEqualToString:@"appearance"]) {
        [self addSpacer:KyoTokSpaceMD];
        [self addTabGlassEntryCard];
        [self addSpacer:KyoTokSpaceLG];
        [self addNickGradientPickerCard];
        [self addSpacer:KyoTokSpaceMD];
        [self addAppIconPickerCard];
        [self addSpacer:KyoTokSpaceMD];
        [self addAvatarShapePickerCard];
        [self addSpacer:KyoTokSpaceMD];
        [self addPetPickerCard];
        [self addSpacer:KyoTokSpaceMD];
        [self addProfileEffectPickerCard];
        [self addSpacer:KyoTokSpaceMD];
        [self addAccentPickerCard];
    } else if ([sectionID isEqualToString:@"system"]) {
        [self addSpacer:KyoTokSpaceLG];
        [self addLanguageCard];
        [self addSpacer:KyoTokSpaceMD];
        [self addSystemActionsCard];
    } else if ([sectionID isEqualToString:@"experimental"]) {
        [self addSpacer:KyoTokSpaceLG];
        [self addLiquidSuiteExpandableCard];
    }
}

- (void)addLiquidSuiteExpandableCard {
    KyoTokSettingItem *masterItem = [KyoTokSettings itemForID:@"lg_tiktok_master"];
    NSArray<KyoTokSettingItem *> *subItems = [KyoTokSettings liquidSuiteItems];
    BOOL masterOn = [KyoTokSettings boolForKey:@"lg_tiktok_master"];
    BOOL expanded = [KyoTokSettings isLiquidSuiteExpanded];
    UIColor *accent = KyoTokAccentColor();

    NSUInteger activeCount = 0;
    for (KyoTokSettingItem *item in subItems) {
        if ([KyoTokSettings isLiquidSuiteEnabledForKey:item.identifier]) activeCount++;
    }

    KyoTokCardView *card = [[KyoTokCardView alloc] initWithFrame:CGRectZero];
    UIStackView *outer = [[UIStackView alloc] initWithFrame:CGRectZero];
    outer.axis = UILayoutConstraintAxisVertical;
    outer.spacing = 0.0;
    outer.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:outer];

    // Header row: chevron + icon + title + active count badge + master switch.
    KyoTokSpringControl *header = [[KyoTokSpringControl alloc] initWithFrame:CGRectZero];
    header.backgroundColor = [UIColor clearColor];
    header.pressedScale = 0.985;
    header.isAccessibilityElement = YES;
    header.accessibilityLabel = masterItem ? masterItem.title : @"Liquid Glass TikTok";
    header.accessibilityValue = [NSString stringWithFormat:KyoTokL(@"%lu из %lu, %@", @"%lu of %lu, %@"),
                                 (unsigned long)activeCount, (unsigned long)subItems.count,
                                 expanded ? KyoTokL(@"развёрнуто", @"expanded") : KyoTokL(@"свёрнуто", @"collapsed")];
    header.accessibilityTraits = UIAccessibilityTraitButton;
    [header addTarget:self action:@selector(handleLiquidSuiteExpandTap) forControlEvents:UIControlEventTouchUpInside];

    UIImageSymbolConfiguration *iconCfg =
        [UIImageSymbolConfiguration configurationWithPointSize:16.5 weight:UIImageSymbolWeightRegular];
    UIImageView *iconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:(masterItem.symbol ?: @"square.stack.3d.up")
                                                                       withConfiguration:iconCfg]];
    iconView.contentMode = UIViewContentModeScaleAspectFit;
    iconView.tintColor = masterOn ? accent : KyoTokTextSecondary();
    iconView.userInteractionEnabled = NO;
    iconView.translatesAutoresizingMaskIntoConstraints = NO;
    [header addSubview:iconView];

    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectZero];
    titleLbl.text = masterItem ? masterItem.title : @"Liquid Glass TikTok";
    titleLbl.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
    titleLbl.textColor = KyoTokTextPrimary();
    titleLbl.userInteractionEnabled = NO;

    UILabel *subLbl = [[UILabel alloc] initWithFrame:CGRectZero];
    subLbl.text = [NSString stringWithFormat:KyoTokL(@"%lu/%lu модулей · нажми, чтобы %@", @"%lu/%lu modules · tap to %@"),
                   (unsigned long)activeCount, (unsigned long)subItems.count,
                   expanded ? KyoTokL(@"свернуть", @"collapse") : KyoTokL(@"выбрать", @"choose")];
    subLbl.font = [UIFont monospacedDigitSystemFontOfSize:12.0 weight:UIFontWeightRegular];
    subLbl.textColor = masterOn ? accent : KyoTokTextSecondary();
    subLbl.userInteractionEnabled = NO;

    UIStackView *txtStack = [[UIStackView alloc] initWithArrangedSubviews:@[ titleLbl, subLbl ]];
    txtStack.axis = UILayoutConstraintAxisVertical;
    txtStack.spacing = 2.0;
    txtStack.userInteractionEnabled = NO;
    txtStack.translatesAutoresizingMaskIntoConstraints = NO;
    [header addSubview:txtStack];

    UIImageSymbolConfiguration *chevCfg =
        [UIImageSymbolConfiguration configurationWithPointSize:12.5 weight:UIImageSymbolWeightSemibold];
    UIImageView *chevron = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:(expanded ? @"chevron.up" : @"chevron.down")
                                                                      withConfiguration:chevCfg]];
    chevron.tintColor = KyoTokTextMuted();
    chevron.contentMode = UIViewContentModeScaleAspectFit;
    chevron.userInteractionEnabled = NO;
    chevron.translatesAutoresizingMaskIntoConstraints = NO;
    [header addSubview:chevron];

    UISwitch *masterSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    masterSwitch.on = masterOn;
    masterSwitch.onTintColor = KyoTokSwitchTintColor(accent);
    masterSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    [masterSwitch addTarget:self action:@selector(handleLiquidSuiteMasterChanged:) forControlEvents:UIControlEventValueChanged];
    [header addSubview:masterSwitch];

    UIView *hdrSep = [[UIView alloc] initWithFrame:CGRectZero];
    hdrSep.backgroundColor = KyoTokHairlineColor();
    hdrSep.hidden = !expanded;
    hdrSep.userInteractionEnabled = NO;
    hdrSep.translatesAutoresizingMaskIntoConstraints = NO;
    [header addSubview:hdrSep];

    [NSLayoutConstraint activateConstraints:@[
        [header.heightAnchor constraintGreaterThanOrEqualToConstant:60.0],
        [iconView.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:KyoTokSpaceLG],
        [iconView.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],
        [iconView.widthAnchor constraintEqualToConstant:22.0],
        [iconView.heightAnchor constraintEqualToConstant:22.0],

        [txtStack.leadingAnchor constraintEqualToAnchor:iconView.trailingAnchor constant:KyoTokSpaceMD],
        [txtStack.topAnchor constraintEqualToAnchor:header.topAnchor constant:10.0],
        [txtStack.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-10.0],
        [txtStack.trailingAnchor constraintLessThanOrEqualToAnchor:chevron.leadingAnchor constant:-8.0],

        [chevron.trailingAnchor constraintEqualToAnchor:masterSwitch.leadingAnchor constant:-10.0],
        [chevron.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],
        [chevron.widthAnchor constraintEqualToConstant:16.0],
        [chevron.heightAnchor constraintEqualToConstant:16.0],

        [masterSwitch.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-KyoTokSpaceLG],
        [masterSwitch.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],

        [hdrSep.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:KyoTokSpaceLG],
        [hdrSep.trailingAnchor constraintEqualToAnchor:header.trailingAnchor],
        [hdrSep.bottomAnchor constraintEqualToAnchor:header.bottomAnchor],
        [hdrSep.heightAnchor constraintEqualToConstant:KyoTokHairline()],
    ]];
    [outer addArrangedSubview:header];

    if (expanded) {
        for (NSUInteger i = 0; i < subItems.count; i++) {
            KyoTokSettingItem *subItem = subItems[i];
            BOOL isIndependent = [subItem.identifier isEqualToString:@"lg_side_drawer"] ||
                                 ([subItem.identifier isEqualToString:@"lg_panels"] &&
                                  [KyoTokSettings boolForKey:@"exp_glass_panels"]);
            BOOL isOn = [KyoTokSettings boolForKey:subItem.identifier];
            KyoTokToggleRow *row = [[KyoTokToggleRow alloc] initWithItem:subItem
                                                                    isOn:isOn
                                                           showSeparator:(i + 1 < subItems.count)];
            BOOL interactive = masterOn || isIndependent;
            row.alpha = interactive ? 1.0 : 0.45;
            row.userInteractionEnabled = interactive;
            row.onToggle = ^(NSString *changedID, BOOL newValue) {
                [KyoTokSettings setBool:newValue forKey:changedID];
                os_log(OS_LOG_DEFAULT, "KyoTok lgSub %{public}@ = %{public}s",
                       changedID, newValue ? "ON" : "OFF");
            };
            [outer addArrangedSubview:row];
        }
    }

    [NSLayoutConstraint activateConstraints:@[
        [outer.topAnchor constraintEqualToAnchor:card.topAnchor],
        [outer.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [outer.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
        [outer.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
    ]];
    [self.contentStack addArrangedSubview:card];
    [self.cascadeViews addObject:card];
}


- (void)addTabGlassEntryCard {
    BOOL glassOn = [KyoTokSettings boolForKey:@"liquid_glass_tabbar"];
    KyoTokNavRow *row = [[KyoTokNavRow alloc] initWithSymbol:@"slider.horizontal.2.square"
                                                       title:KyoTokL(@"Настройка стекла дока", @"Dock Glass Settings")
                                                    subtitle:KyoTokL(@"Стиль, пилюля, тинт, радиус и тень", @"Style, pill, tint, radius & shadow")
                                                       value:[KyoTokSettings tabGlassSummary]
                                                 valueActive:glassOn
                                              trailingSymbol:@"chevron.right"
                                               showSeparator:NO];
    [row addTarget:self action:@selector(openTabGlassConfigurator) forControlEvents:UIControlEventTouchUpInside];
    UIView *card = [self buildGroupCardWithViews:@[ row ]];
    [self.contentStack addArrangedSubview:card];
}


- (UIView *)buildInlineToggleRowWithTitle:(NSString *)title
                                 subtitle:(NSString *)subtitle
                                     isOn:(BOOL)isOn
                                   action:(SEL)action
                            showSeparator:(BOOL)showSeparator {
    UIView *row = [[UIView alloc] initWithFrame:CGRectZero];
    UILabel *t = [[UILabel alloc] initWithFrame:CGRectZero];
    t.text = title;
    t.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium];
    t.textColor = KyoTokTextPrimary();

    UILabel *sub = [[UILabel alloc] initWithFrame:CGRectZero];
    sub.text = subtitle;
    sub.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightRegular];
    sub.textColor = KyoTokTextSecondary();

    UIStackView *textStack = [[UIStackView alloc] initWithArrangedSubviews:@[ t, sub ]];
    textStack.axis = UILayoutConstraintAxisVertical;
    textStack.spacing = 2.0;
    textStack.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:textStack];

    UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectZero];
    sw.on = isOn;
    sw.onTintColor = KyoTokSwitchTintColor(KyoTokAccentColor());
    sw.translatesAutoresizingMaskIntoConstraints = NO;
    [sw addTarget:self action:action forControlEvents:UIControlEventValueChanged];
    [row addSubview:sw];

    UIView *sep = [[UIView alloc] initWithFrame:CGRectZero];
    sep.backgroundColor = KyoTokHairlineColor();
    sep.hidden = !showSeparator;
    sep.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:sep];

    [NSLayoutConstraint activateConstraints:@[
        [row.heightAnchor constraintGreaterThanOrEqualToConstant:54.0],
        [textStack.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:KyoTokSpaceLG],
        [textStack.topAnchor constraintEqualToAnchor:row.topAnchor constant:9.0],
        [textStack.bottomAnchor constraintEqualToAnchor:row.bottomAnchor constant:-9.0],
        [textStack.trailingAnchor constraintLessThanOrEqualToAnchor:sw.leadingAnchor constant:-KyoTokSpaceMD],
        [sw.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-KyoTokSpaceLG],
        [sw.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [sep.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:KyoTokSpaceLG],
        [sep.trailingAnchor constraintEqualToAnchor:row.trailingAnchor],
        [sep.bottomAnchor constraintEqualToAnchor:row.bottomAnchor],
        [sep.heightAnchor constraintEqualToConstant:KyoTokHairline()],
    ]];
    return row;
}

- (UIView *)buildInlineSliderRowWithTitle:(NSString *)title
                                valueText:(NSString *)valueText
                                 valueOut:(UILabel * __autoreleasing *)valueOut
                                      min:(float)minVal
                                      max:(float)maxVal
                                    value:(float)value
                                   action:(SEL)action
                            showSeparator:(BOOL)showSeparator {
    UIView *row = [[UIView alloc] initWithFrame:CGRectZero];
    UILabel *t = [[UILabel alloc] initWithFrame:CGRectZero];
    t.text = title;
    t.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightMedium];
    t.textColor = KyoTokTextPrimary();

    UILabel *v = [[UILabel alloc] initWithFrame:CGRectZero];
    v.text = valueText;
    v.font = [UIFont monospacedDigitSystemFontOfSize:13.0 weight:UIFontWeightMedium];
    v.textColor = KyoTokAccentColor();
    v.textAlignment = NSTextAlignmentRight;
    if (valueOut) *valueOut = v;

    UIStackView *top = [[UIStackView alloc] initWithArrangedSubviews:@[ t, v ]];
    top.axis = UILayoutConstraintAxisHorizontal;
    top.alignment = UIStackViewAlignmentCenter;

    UISlider *slider = [[UISlider alloc] initWithFrame:CGRectZero];
    slider.minimumValue = minVal;
    slider.maximumValue = maxVal;
    slider.value = value;
    slider.minimumTrackTintColor = KyoTokSwitchTintColor(KyoTokAccentColor());
    slider.maximumTrackTintColor = [UIColor colorWithWhite:1.0 alpha:0.16];
    [slider addTarget:self action:action forControlEvents:UIControlEventValueChanged];

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[ top, slider ]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 6.0;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:stack];

    UIView *sep = [[UIView alloc] initWithFrame:CGRectZero];
    sep.backgroundColor = KyoTokHairlineColor();
    sep.hidden = !showSeparator;
    sep.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:sep];

    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:row.topAnchor constant:10.0],
        [stack.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:KyoTokSpaceLG],
        [stack.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-KyoTokSpaceLG],
        [stack.bottomAnchor constraintEqualToAnchor:row.bottomAnchor constant:-10.0],
        [sep.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:KyoTokSpaceLG],
        [sep.trailingAnchor constraintEqualToAnchor:row.trailingAnchor],
        [sep.bottomAnchor constraintEqualToAnchor:row.bottomAnchor],
        [sep.heightAnchor constraintEqualToConstant:KyoTokHairline()],
    ]];
    return row;
}

- (UIView *)buildChipSelectorWithTitle:(NSString *)title
                                labels:(NSArray<NSString *> *)labels
                         selectedIndex:(NSInteger)selectedIndex
                                action:(SEL)action {
    UIStackView *outer = [[UIStackView alloc] initWithFrame:CGRectZero];
    outer.axis = UILayoutConstraintAxisVertical;
    outer.spacing = 8.0;

    UILabel *hdr = [[UILabel alloc] initWithFrame:CGRectZero];
    hdr.text = title;
    hdr.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
    hdr.textColor = KyoTokTextSecondary();
    [outer addArrangedSubview:hdr];

    UIColor *accent = KyoTokAccentColor();
    UIStackView *row = [[UIStackView alloc] initWithFrame:CGRectZero];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 8.0;
    row.distribution = UIStackViewDistributionFillEqually;
    for (NSUInteger i = 0; i < labels.count; i++) {
        BOOL active = ((NSInteger)i == selectedIndex);
        KyoTokSpringButton *btn = [KyoTokSpringButton buttonWithType:UIButtonTypeCustom];
        btn.tag = (NSInteger)i;
        btn.layer.cornerCurve = kCACornerCurveContinuous;
        btn.layer.cornerRadius = 10.0;
        btn.backgroundColor = active ? accent : [UIColor colorWithWhite:1.0 alpha:0.08];
        [btn setTitle:labels[i] forState:UIControlStateNormal];
        [btn setTitleColor:(active ? KyoTokInkOnAccent(accent) : KyoTokTextPrimary()) forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:(active ? UIFontWeightSemibold : UIFontWeightMedium)];
        [btn.heightAnchor constraintEqualToConstant:34.0].active = YES;
        [btn addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
        [row addArrangedSubview:btn];
    }
    [outer addArrangedSubview:row];
    return outer;
}

- (void)buildTabGlassConfiguratorScreen {
    UIView *headerWrap = [[UIView alloc] initWithFrame:CGRectZero];
    UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    titleLabel.text = KyoTokL(@"Стекло дока", @"Dock Glass");
    titleLabel.font = KyoTokRoundedFont(26.0, UIFontWeightBold);
    titleLabel.textColor = KyoTokTextPrimary();
    titleLabel.accessibilityTraits = UIAccessibilityTraitHeader;

    UILabel *subtitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    subtitleLabel.text = KyoTokL(@"Изменения сразу применяются к нижнему бару", @"Changes apply live to the bottom tab bar");
    subtitleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightRegular];
    subtitleLabel.textColor = KyoTokTextSecondary();
    subtitleLabel.numberOfLines = 0;

    UIStackView *hdrStack = [[UIStackView alloc] initWithArrangedSubviews:@[ titleLabel, subtitleLabel ]];
    hdrStack.axis = UILayoutConstraintAxisVertical;
    hdrStack.spacing = KyoTokSpaceXS;
    hdrStack.translatesAutoresizingMaskIntoConstraints = NO;
    [headerWrap addSubview:hdrStack];
    [NSLayoutConstraint activateConstraints:@[
        [hdrStack.leadingAnchor constraintEqualToAnchor:headerWrap.leadingAnchor constant:4.0],
        [hdrStack.trailingAnchor constraintEqualToAnchor:headerWrap.trailingAnchor constant:-4.0],
        [hdrStack.topAnchor constraintEqualToAnchor:headerWrap.topAnchor],
        [hdrStack.bottomAnchor constraintEqualToAnchor:headerWrap.bottomAnchor],
    ]];
    [self.contentStack addArrangedSubview:headerWrap];
    [self addSpacer:KyoTokSpaceLG];

    if (![KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) {
        UIColor *accent = KyoTokAccentColor();
        UIView *bannerRow = [[UIView alloc] initWithFrame:CGRectZero];
        UILabel *t = [[UILabel alloc] initWithFrame:CGRectZero];
        t.text = KyoTokL(@"Liquid Glass выключен", @"Liquid Glass is off");
        t.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightSemibold];
        t.textColor = KyoTokTextPrimary();
        UILabel *sub = [[UILabel alloc] initWithFrame:CGRectZero];
        sub.text = KyoTokL(@"Включи, чтобы увидеть стиль на баре TikTok", @"Enable to preview on the TikTok tab bar");
        sub.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightRegular];
        sub.textColor = KyoTokTextSecondary();
        sub.numberOfLines = 0;
        UIStackView *txt = [[UIStackView alloc] initWithArrangedSubviews:@[ t, sub ]];
        txt.axis = UILayoutConstraintAxisVertical;
        txt.spacing = 2.0;
        txt.translatesAutoresizingMaskIntoConstraints = NO;
        [bannerRow addSubview:txt];

        UIButtonConfiguration *enableCfg = [UIButtonConfiguration plainButtonConfiguration];
        enableCfg.contentInsets = NSDirectionalEdgeInsetsMake(7.0, 12.0, 7.0, 12.0);
        enableCfg.baseForegroundColor = KyoTokInkOnAccent(accent);
        enableCfg.title = KyoTokL(@"Включить", @"Enable");
        enableCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
            NSMutableDictionary *attrs = [incoming mutableCopy];
            attrs[NSFontAttributeName] = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
            return attrs;
        };
        KyoTokSpringButton *enableBtn = [KyoTokSpringButton buttonWithType:UIButtonTypeCustom];
        enableBtn.configuration = enableCfg;
        enableBtn.backgroundColor = accent;
        enableBtn.layer.cornerCurve = kCACornerCurveContinuous;
        enableBtn.layer.cornerRadius = 10.0;
        enableBtn.translatesAutoresizingMaskIntoConstraints = NO;
        [enableBtn addTarget:self action:@selector(handleTabGlassEnableTap) forControlEvents:UIControlEventTouchUpInside];
        [bannerRow addSubview:enableBtn];

        [NSLayoutConstraint activateConstraints:@[
            [txt.leadingAnchor constraintEqualToAnchor:bannerRow.leadingAnchor constant:KyoTokSpaceLG],
            [txt.topAnchor constraintEqualToAnchor:bannerRow.topAnchor constant:12.0],
            [txt.bottomAnchor constraintEqualToAnchor:bannerRow.bottomAnchor constant:-12.0],
            [txt.trailingAnchor constraintLessThanOrEqualToAnchor:enableBtn.leadingAnchor constant:-12.0],
            [enableBtn.trailingAnchor constraintEqualToAnchor:bannerRow.trailingAnchor constant:-KyoTokSpaceMD],
            [enableBtn.centerYAnchor constraintEqualToAnchor:bannerRow.centerYAnchor],
        ]];
        [self.contentStack addArrangedSubview:[self buildGroupCardWithViews:@[ bannerRow ]]];
        [self addSpacer:KyoTokSpaceMD];
    }

    if (!self.tabGlassPreview) {
        self.tabGlassPreview = [[KyoTokTabGlassPreviewView alloc] initWithFrame:CGRectZero];
        [self.tabGlassPreview.heightAnchor constraintEqualToConstant:164.0].active = YES;
    }
    [self.tabGlassPreview refreshAnimated:NO];
    [self.contentStack addArrangedSubview:self.tabGlassPreview];
    [self addSpacer:KyoTokSpaceLG];

    // Style & theme card.
    KyoTokCardView *matCard = [[KyoTokCardView alloc] initWithFrame:CGRectZero];
    UIStackView *matStack = [[UIStackView alloc] initWithFrame:CGRectZero];
    matStack.axis = UILayoutConstraintAxisVertical;
    matStack.spacing = 12.0;
    matStack.translatesAutoresizingMaskIntoConstraints = NO;
    [matCard addSubview:matStack];
    NSInteger styleIdx = [[KyoTokSettings tabGlassStyle] isEqualToString:@"clear"] ? 1 : 0;
    [matStack addArrangedSubview:[self buildChipSelectorWithTitle:KyoTokL(@"Материал", @"Material")
                                                          labels:@[ @"Tinted", @"Clear" ]
                                                   selectedIndex:styleIdx
                                                          action:@selector(handleTabGlassStyleTap:)]];
    NSString *theme = [KyoTokSettings tabGlassTheme];
    NSInteger themeIdx = [theme isEqualToString:@"dark"] ? 1 : ([theme isEqualToString:@"light"] ? 2 : 0);
    [matStack addArrangedSubview:[self buildChipSelectorWithTitle:KyoTokL(@"Тема", @"Theme")
                                                          labels:@[ KyoTokL(@"Авто", @"Auto"), KyoTokL(@"Тёмная", @"Dark"), KyoTokL(@"Светлая", @"Light") ]
                                                   selectedIndex:themeIdx
                                                          action:@selector(handleTabGlassThemeTap:)]];
    [NSLayoutConstraint activateConstraints:@[
        [matStack.topAnchor constraintEqualToAnchor:matCard.topAnchor constant:12.0],
        [matStack.leadingAnchor constraintEqualToAnchor:matCard.leadingAnchor constant:12.0],
        [matStack.trailingAnchor constraintEqualToAnchor:matCard.trailingAnchor constant:-12.0],
        [matStack.bottomAnchor constraintEqualToAnchor:matCard.bottomAnchor constant:-12.0],
    ]];
    [self.contentStack addArrangedSubview:matCard];
    [self addSpacer:KyoTokSpaceMD];

    // Capsule geometry card.
    double radiusVal = [KyoTokSettings tabGlassRadius];
    NSString *radiusText = (radiusVal <= 0.5) ? KyoTokL(@"Авто", @"Auto") : [NSString stringWithFormat:@"%.0f pt", radiusVal];
    UILabel *radLbl = nil;
    UIView *autoFitRow = [self buildInlineToggleRowWithTitle:KyoTokL(@"Автоподгонка", @"Auto-Fit")
                                                    subtitle:KyoTokL(@"Обнимает видимые кнопки дока", @"Hugs visible dock buttons")
                                                        isOn:[KyoTokSettings tabGlassAutoFit]
                                                      action:@selector(handleTabGlassAutoFitChanged:)
                                               showSeparator:YES];
    UIView *shadowRow = [self buildInlineToggleRowWithTitle:KyoTokL(@"Тень под капсулой", @"Capsule Shadow")
                                                   subtitle:KyoTokL(@"Мягко отделяет стекло от видео", @"Softly separates glass from video")
                                                       isOn:[KyoTokSettings tabGlassShadowEnabled]
                                                     action:@selector(handleTabGlassShadowChanged:)
                                              showSeparator:YES];
    UIView *radiusRow = [self buildInlineSliderRowWithTitle:KyoTokL(@"Скругление", @"Corner Radius")
                                                  valueText:radiusText
                                                   valueOut:&radLbl
                                                        min:15.0
                                                        max:34.0
                                                      value:(radiusVal <= 0.5 ? 15.0f : (float)radiusVal)
                                                     action:@selector(handleTabGlassRadiusChanged:)
                                              showSeparator:NO];
    self.radiusValueLabel = radLbl;
    [self.contentStack addArrangedSubview:[self buildGroupCardWithViews:@[ autoFitRow, shadowRow, radiusRow ]]];
    [self addSpacer:KyoTokSpaceMD];

    // Active tab pill card.
    BOOL pillEnabled = [KyoTokSettings tabGlassPillEnabled];
    double pillAlpha = [KyoTokSettings tabGlassPillAlpha];
    UILabel *pillLbl = nil;
    UIView *pillRow = [self buildInlineToggleRowWithTitle:KyoTokL(@"Пилюля активной вкладки", @"Active Tab Pill")
                                                 subtitle:KyoTokL(@"Плавное выделение выбранной иконки", @"Smooth highlight on selected icon")
                                                     isOn:pillEnabled
                                                   action:@selector(handleTabGlassPillChanged:)
                                            showSeparator:YES];
    UIView *pillAlphaRow = [self buildInlineSliderRowWithTitle:KyoTokL(@"Яркость пилюли", @"Pill Opacity")
                                                     valueText:[NSString stringWithFormat:@"%.0f%%", pillAlpha * 100.0]
                                                      valueOut:&pillLbl
                                                           min:0.08f
                                                           max:0.45f
                                                         value:(float)pillAlpha
                                                        action:@selector(handleTabGlassPillAlphaChanged:)
                                                 showSeparator:NO];
    pillAlphaRow.alpha = pillEnabled ? 1.0 : 0.42;
    pillAlphaRow.userInteractionEnabled = pillEnabled;
    self.pillAlphaRowView = pillAlphaRow;
    self.pillAlphaValueLabel = pillLbl;
    [self.contentStack addArrangedSubview:[self buildGroupCardWithViews:@[ pillRow, pillAlphaRow ]]];
    [self addSpacer:KyoTokSpaceMD];

    // Tint card.
    NSString *tintID = [KyoTokSettings tabGlassTintID];
    double tintAlpha = [KyoTokSettings tabGlassTintAlpha];
    KyoTokCardView *tintCard = [[KyoTokCardView alloc] initWithFrame:CGRectZero];
    UIStackView *tintOuter = [[UIStackView alloc] initWithFrame:CGRectZero];
    tintOuter.axis = UILayoutConstraintAxisVertical;
    tintOuter.spacing = 10.0;
    tintOuter.translatesAutoresizingMaskIntoConstraints = NO;
    [tintCard addSubview:tintOuter];

    UIStackView *swWrap = [[UIStackView alloc] initWithFrame:CGRectZero];
    swWrap.axis = UILayoutConstraintAxisVertical;
    swWrap.spacing = 10.0;
    UILabel *tintTitle = [[UILabel alloc] initWithFrame:CGRectZero];
    tintTitle.text = KyoTokL(@"Тинт стекла", @"Glass Tint");
    tintTitle.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
    tintTitle.textColor = KyoTokTextSecondary();
    [swWrap addArrangedSubview:tintTitle];

    UIStackView *swRow = [[UIStackView alloc] initWithFrame:CGRectZero];
    swRow.axis = UILayoutConstraintAxisHorizontal;
    swRow.distribution = UIStackViewDistributionEqualSpacing;
    swRow.alignment = UIStackViewAlignmentCenter;

    // "None" swatch at tag = -1 (stored as 100).
    BOOL noneSelected = [tintID isEqualToString:@"none"];
    KyoTokSpringButton *noneBtn = [KyoTokSpringButton buttonWithType:UIButtonTypeCustom];
    noneBtn.tag = 100;
    noneBtn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
    noneBtn.layer.cornerRadius = 15.0;
    noneBtn.layer.borderWidth = noneSelected ? 2.0 : 0.5;
    noneBtn.layer.borderColor = noneSelected ? [UIColor whiteColor].CGColor : [UIColor colorWithWhite:1.0 alpha:0.22].CGColor;
    UIImageSymbolConfiguration *slashCfg = [UIImageSymbolConfiguration configurationWithPointSize:12.0 weight:UIImageSymbolWeightMedium];
    [noneBtn setImage:[UIImage systemImageNamed:@"circle.slash" withConfiguration:slashCfg] forState:UIControlStateNormal];
    noneBtn.tintColor = KyoTokTextSecondary();
    noneBtn.accessibilityLabel = KyoTokL(@"Без тинта", @"No tint");
    [noneBtn.widthAnchor constraintEqualToConstant:30.0].active = YES;
    [noneBtn.heightAnchor constraintEqualToConstant:30.0].active = YES;
    [noneBtn addTarget:self action:@selector(handleTabGlassTintTap:) forControlEvents:UIControlEventTouchUpInside];
    [swRow addArrangedSubview:noneBtn];

    NSArray<KyoTokAccentOption *> *accents = [KyoTokSettings allAccents];
    for (NSUInteger i = 0; i < accents.count; i++) {
        KyoTokAccentOption *opt = accents[i];
        BOOL selected = [opt.identifier isEqualToString:tintID];
        UIColor *swColor = [UIColor colorWithRed:opt.red green:opt.green blue:opt.blue alpha:1.0];
        KyoTokSpringButton *btn = [KyoTokSpringButton buttonWithType:UIButtonTypeCustom];
        btn.tag = (NSInteger)i;
        btn.backgroundColor = swColor;
        btn.layer.cornerRadius = 15.0;
        btn.layer.borderWidth = selected ? 2.0 : 0.5;
        btn.layer.borderColor = selected ? [UIColor whiteColor].CGColor : [UIColor colorWithWhite:1.0 alpha:0.22].CGColor;
        btn.accessibilityLabel = opt.name;
        [btn.widthAnchor constraintEqualToConstant:30.0].active = YES;
        [btn.heightAnchor constraintEqualToConstant:30.0].active = YES;
        if (selected) {
            UIImageSymbolConfiguration *chkCfg = [UIImageSymbolConfiguration configurationWithPointSize:11.5 weight:UIImageSymbolWeightBold];
            [btn setImage:[UIImage systemImageNamed:@"checkmark" withConfiguration:chkCfg] forState:UIControlStateNormal];
            btn.tintColor = KyoTokInkOnAccent(swColor);
        }
        [btn addTarget:self action:@selector(handleTabGlassTintTap:) forControlEvents:UIControlEventTouchUpInside];
        [swRow addArrangedSubview:btn];
    }
    [swWrap addArrangedSubview:swRow];

    UIView *swContainer = [[UIView alloc] initWithFrame:CGRectZero];
    swWrap.translatesAutoresizingMaskIntoConstraints = NO;
    [swContainer addSubview:swWrap];
    [NSLayoutConstraint activateConstraints:@[
        [swWrap.topAnchor constraintEqualToAnchor:swContainer.topAnchor constant:12.0],
        [swWrap.leadingAnchor constraintEqualToAnchor:swContainer.leadingAnchor constant:KyoTokSpaceLG],
        [swWrap.trailingAnchor constraintEqualToAnchor:swContainer.trailingAnchor constant:-KyoTokSpaceLG],
        [swWrap.bottomAnchor constraintEqualToAnchor:swContainer.bottomAnchor constant:-4.0],
    ]];
    [tintOuter addArrangedSubview:swContainer];

    UILabel *tintLbl = nil;
    UIView *tintAlphaRow = [self buildInlineSliderRowWithTitle:KyoTokL(@"Плотность тинта", @"Tint Strength")
                                                     valueText:[NSString stringWithFormat:@"%.0f%%", tintAlpha * 100.0]
                                                      valueOut:&tintLbl
                                                           min:0.0f
                                                           max:0.45f
                                                         value:(float)tintAlpha
                                                        action:@selector(handleTabGlassTintAlphaChanged:)
                                                 showSeparator:NO];
    tintAlphaRow.alpha = noneSelected ? 0.42 : 1.0;
    tintAlphaRow.userInteractionEnabled = !noneSelected;
    self.tintAlphaRowView = tintAlphaRow;
    self.tintAlphaValueLabel = tintLbl;
    [tintOuter addArrangedSubview:tintAlphaRow];

    [NSLayoutConstraint activateConstraints:@[
        [tintOuter.topAnchor constraintEqualToAnchor:tintCard.topAnchor],
        [tintOuter.leadingAnchor constraintEqualToAnchor:tintCard.leadingAnchor],
        [tintOuter.trailingAnchor constraintEqualToAnchor:tintCard.trailingAnchor],
        [tintOuter.bottomAnchor constraintEqualToAnchor:tintCard.bottomAnchor],
    ]];
    [self.contentStack addArrangedSubview:tintCard];
    [self addSpacer:KyoTokSpaceLG];

    // Reset button card with live customized status.
    BOOL customized = [KyoTokSettings isTabGlassCustomized];
    UIView *resetRow = [[UIView alloc] initWithFrame:CGRectZero];
    UIButton *resetGlassBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [resetGlassBtn setTitle:KyoTokL(@"Сбросить стиль дока", @"Reset Dock Style") forState:UIControlStateNormal];
    UIColor *resetTint = customized
        ? [UIColor colorWithRed:1.0 green:0.38 blue:0.35 alpha:1.0]
        : KyoTokTextMuted();
    [resetGlassBtn setTitleColor:resetTint forState:UIControlStateNormal];
    resetGlassBtn.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium];
    resetGlassBtn.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
    resetGlassBtn.enabled = customized;
    resetGlassBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [resetGlassBtn addTarget:self action:@selector(handleTabGlassResetTap) forControlEvents:UIControlEventTouchUpInside];
    [resetRow addSubview:resetGlassBtn];

    UILabel *statusLbl = [[UILabel alloc] initWithFrame:CGRectZero];
    statusLbl.text = customized ? KyoTokL(@"Изменено", @"Custom") : KyoTokL(@"По умолчанию", @"Default");
    statusLbl.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightMedium];
    statusLbl.textColor = customized ? KyoTokAccentColor() : KyoTokTextMuted();
    statusLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [resetRow addSubview:statusLbl];

    [NSLayoutConstraint activateConstraints:@[
        [resetRow.heightAnchor constraintEqualToConstant:48.0],
        [resetGlassBtn.leadingAnchor constraintEqualToAnchor:resetRow.leadingAnchor constant:KyoTokSpaceLG],
        [resetGlassBtn.topAnchor constraintEqualToAnchor:resetRow.topAnchor],
        [resetGlassBtn.bottomAnchor constraintEqualToAnchor:resetRow.bottomAnchor],
        [resetGlassBtn.trailingAnchor constraintLessThanOrEqualToAnchor:statusLbl.leadingAnchor constant:-10.0],
        [statusLbl.trailingAnchor constraintEqualToAnchor:resetRow.trailingAnchor constant:-KyoTokSpaceLG],
        [statusLbl.centerYAnchor constraintEqualToAnchor:resetRow.centerYAnchor],
    ]];
    [self.contentStack addArrangedSubview:[self buildGroupCardWithViews:@[ resetRow ]]];
}


- (void)addPickerCardHeaderWithTitle:(NSString *)title
                          activeName:(NSString *)activeName
                         activeColor:(UIColor *)activeColor
                            toParent:(UIStackView *)cardStack {
    UIStackView *hdr = [[UIStackView alloc] initWithFrame:CGRectZero];
    hdr.axis = UILayoutConstraintAxisHorizontal;
    hdr.alignment = UIStackViewAlignmentCenter;

    UILabel *left = [[UILabel alloc] initWithFrame:CGRectZero];
    left.text = title;
    left.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
    left.textColor = KyoTokTextSecondary();

    UILabel *right = [[UILabel alloc] initWithFrame:CGRectZero];
    right.text = activeName ?: @"";
    right.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
    right.textColor = activeColor ?: KyoTokTextPrimary();
    right.textAlignment = NSTextAlignmentRight;
    [right setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    [hdr addArrangedSubview:left];
    [hdr addArrangedSubview:right];
    [cardStack addArrangedSubview:hdr];
}

- (void)addFeedFiltersCard {
    BOOL enabled = [KyoTokSettings boolForKey:@"feed_filters"];
    NSUInteger wordCount = [KyoTokSettings feedStopWordTokens].count;
    NSInteger maxDur = [KyoTokSettings feedMaxDurationSec];
    BOOL hideSlides = [KyoTokSettings boolForKey:@"hide_slideshows"];
    UIColor *accent = KyoTokAccentColor();

    KyoTokCardView *card = [[KyoTokCardView alloc] initWithFrame:CGRectZero];
    UIStackView *outer = [[UIStackView alloc] initWithFrame:CGRectZero];
    outer.axis = UILayoutConstraintAxisVertical;
    outer.spacing = 0.0;
    outer.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:outer];

    NSString *wordsVal = wordCount > 0
        ? [NSString stringWithFormat:@"%lu", (unsigned long)wordCount]
        : KyoTokL(@"Пусто", @"Empty");
    NSString *wordsSub = wordCount > 0
        ? [KyoTokSettings feedStopWords]
        : KyoTokL(@"Скрывать видео по словам и #хештегам", @"Skip videos matching words or #hashtags");
    KyoTokNavRow *wordsRow = [[KyoTokNavRow alloc] initWithSymbol:@"text.magnifyingglass"
                                                            title:KyoTokL(@"Стоп-слова и хештеги", @"Stop-Words & Hashtags")
                                                         subtitle:wordsSub
                                                            value:wordsVal
                                                      valueActive:(enabled && wordCount > 0)
                                                   trailingSymbol:@"pencil"
                                                    showSeparator:YES];
    [wordsRow addTarget:self action:@selector(handleEditFeedStopWordsTap) forControlEvents:UIControlEventTouchUpInside];
    [outer addArrangedSubview:wordsRow];

    // Max duration chips row
    UIView *durWrap = [[UIView alloc] initWithFrame:CGRectZero];
    UIStackView *durStack = [[UIStackView alloc] initWithFrame:CGRectZero];
    durStack.axis = UILayoutConstraintAxisVertical;
    durStack.spacing = 8.0;
    durStack.translatesAutoresizingMaskIntoConstraints = NO;
    [durWrap addSubview:durStack];

    NSString *durLabel = maxDur > 0
        ? [NSString stringWithFormat:KyoTokL(@"до %ld сек", @"≤ %ld sec"), (long)maxDur]
        : KyoTokL(@"Без лимита", @"No limit");
    [self addPickerCardHeaderWithTitle:KyoTokL(@"Макс. длительность", @"Max Duration")
                            activeName:durLabel
                           activeColor:(enabled && maxDur > 0 ? accent : KyoTokTextSecondary())
                              toParent:durStack];

    NSArray<NSNumber *> *durPresets = @[ @0, @15, @30, @60, @180 ];
    NSArray<NSString *> *durTitles = @[ KyoTokL(@"Выкл", @"Off"), @"15s", @"30s", @"60s", @"3m" ];
    UIStackView *durChips = [[UIStackView alloc] initWithFrame:CGRectZero];
    durChips.axis = UILayoutConstraintAxisHorizontal;
    durChips.spacing = 6.0;
    durChips.distribution = UIStackViewDistributionFillEqually;
    BOOL matchedPreset = NO;
    for (NSUInteger i = 0; i < durPresets.count; i++) {
        BOOL active = (maxDur == durPresets[i].integerValue);
        if (active) matchedPreset = YES;
        KyoTokSpringButton *btn = [KyoTokSpringButton buttonWithType:UIButtonTypeCustom];
        btn.tag = (NSInteger)i;
        btn.layer.cornerCurve = kCACornerCurveContinuous;
        btn.layer.cornerRadius = 9.0;
        btn.backgroundColor = active ? accent : [UIColor colorWithWhite:1.0 alpha:0.08];
        [btn setTitle:durTitles[i] forState:UIControlStateNormal];
        [btn setTitleColor:(active ? KyoTokInkOnAccent(accent) : KyoTokTextPrimary()) forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:12.0 weight:(active ? UIFontWeightSemibold : UIFontWeightMedium)];
        [btn.heightAnchor constraintEqualToConstant:32.0].active = YES;
        [btn addTarget:self action:@selector(handleFeedMaxDurationChipTap:) forControlEvents:UIControlEventTouchUpInside];
        [durChips addArrangedSubview:btn];
    }
    KyoTokSpringButton *customDurBtn = [KyoTokSpringButton buttonWithType:UIButtonTypeCustom];
    customDurBtn.tag = 99;
    customDurBtn.layer.cornerCurve = kCACornerCurveContinuous;
    customDurBtn.layer.cornerRadius = 9.0;
    customDurBtn.backgroundColor = (!matchedPreset && maxDur > 0) ? accent : [UIColor colorWithWhite:1.0 alpha:0.08];
    [customDurBtn setTitle:(!matchedPreset && maxDur > 0 ? [NSString stringWithFormat:@"%lds", (long)maxDur] : @"…")
                  forState:UIControlStateNormal];
    [customDurBtn setTitleColor:((!matchedPreset && maxDur > 0) ? KyoTokInkOnAccent(accent) : KyoTokTextPrimary())
                       forState:UIControlStateNormal];
    customDurBtn.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:12.0 weight:UIFontWeightSemibold];
    [customDurBtn.heightAnchor constraintEqualToConstant:32.0].active = YES;
    [customDurBtn addTarget:self action:@selector(handleFeedMaxDurationChipTap:) forControlEvents:UIControlEventTouchUpInside];
    [durChips addArrangedSubview:customDurBtn];
    [durStack addArrangedSubview:durChips];

    UIView *durSep = [[UIView alloc] initWithFrame:CGRectZero];
    durSep.backgroundColor = KyoTokHairlineColor();
    durSep.translatesAutoresizingMaskIntoConstraints = NO;
    [durWrap addSubview:durSep];

    [NSLayoutConstraint activateConstraints:@[
        [durStack.topAnchor constraintEqualToAnchor:durWrap.topAnchor constant:12.0],
        [durStack.leadingAnchor constraintEqualToAnchor:durWrap.leadingAnchor constant:KyoTokSpaceLG],
        [durStack.trailingAnchor constraintEqualToAnchor:durWrap.trailingAnchor constant:-KyoTokSpaceLG],
        [durStack.bottomAnchor constraintEqualToAnchor:durWrap.bottomAnchor constant:-12.0],
        [durSep.leadingAnchor constraintEqualToAnchor:durWrap.leadingAnchor constant:KyoTokSpaceLG],
        [durSep.trailingAnchor constraintEqualToAnchor:durWrap.trailingAnchor],
        [durSep.bottomAnchor constraintEqualToAnchor:durWrap.bottomAnchor],
        [durSep.heightAnchor constraintEqualToConstant:KyoTokHairline()],
    ]];
    [outer addArrangedSubview:durWrap];

    UIView *slidesRow = [self buildInlineToggleRowWithTitle:KyoTokL(@"Пропускать слайдшоу", @"Hide Slideshows")
                                                   subtitle:KyoTokL(@"Скрывать фото-карусели в ленте", @"Skip photo carousel posts in feed")
                                                       isOn:hideSlides
                                                     action:@selector(handleHideSlideshowsChanged:)
                                              showSeparator:NO];
    [outer addArrangedSubview:slidesRow];

    [NSLayoutConstraint activateConstraints:@[
        [outer.topAnchor constraintEqualToAnchor:card.topAnchor],
        [outer.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [outer.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
        [outer.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
    ]];
    [self.contentStack addArrangedSubview:card];
}

- (void)addSpeedSelectorCard {
    double saved = [KyoTokSettings savedPlaybackRate];
    double holdRate = [KyoTokSettings holdPlaybackRate];
    BOOL holdOn = [KyoTokSettings boolForKey:@"hold_speed_enabled"];
    UIColor *accent = KyoTokAccentColor();

    KyoTokCardView *card = [[KyoTokCardView alloc] initWithFrame:CGRectZero];
    UIStackView *outer = [[UIStackView alloc] initWithFrame:CGRectZero];
    outer.axis = UILayoutConstraintAxisVertical;
    outer.spacing = 10.0;
    outer.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:outer];

    [self addPickerCardHeaderWithTitle:KyoTokL(@"Скорость по умолчанию", @"Default Speed")
                            activeName:[NSString stringWithFormat:@"%.2g×", saved]
                           activeColor:accent
                              toParent:outer];

    NSArray<NSNumber *> *rates = @[ @1.0, @1.25, @1.5, @2.0 ];
    NSArray<NSString *> *titles = @[ @"1×", @"1.25×", @"1.5×", @"2×" ];
    UIStackView *chipRow = [[UIStackView alloc] initWithFrame:CGRectZero];
    chipRow.axis = UILayoutConstraintAxisHorizontal;
    chipRow.spacing = 8.0;
    chipRow.distribution = UIStackViewDistributionFillEqually;

    for (NSUInteger i = 0; i < rates.count; i++) {
        BOOL active = fabs(saved - rates[i].doubleValue) < 0.05;
        KyoTokSpringButton *btn = [KyoTokSpringButton buttonWithType:UIButtonTypeCustom];
        btn.tag = (NSInteger)i;
        btn.layer.cornerCurve = kCACornerCurveContinuous;
        btn.layer.cornerRadius = 10.0;
        btn.backgroundColor = active ? accent : [UIColor colorWithWhite:1.0 alpha:0.08];
        [btn setTitle:titles[i] forState:UIControlStateNormal];
        [btn setTitleColor:(active ? KyoTokInkOnAccent(accent) : KyoTokTextPrimary()) forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:13.5
                                                               weight:(active ? UIFontWeightSemibold : UIFontWeightMedium)];
        [btn.heightAnchor constraintEqualToConstant:34.0].active = YES;
        [btn addTarget:self action:@selector(handleSpeedChipTap:) forControlEvents:UIControlEventTouchUpInside];
        [chipRow addArrangedSubview:btn];
    }
    [outer addArrangedSubview:chipRow];

    UIView *div = [[UIView alloc] initWithFrame:CGRectZero];
    div.backgroundColor = KyoTokHairlineColor();
    [div.heightAnchor constraintEqualToConstant:KyoTokHairline()].active = YES;
    [outer addArrangedSubview:div];

    [self addPickerCardHeaderWithTitle:KyoTokL(@"Скорость при удержании", @"Hold-Edge Speed")
                            activeName:[NSString stringWithFormat:@"%.2g×", holdRate]
                           activeColor:(holdOn ? accent : KyoTokTextSecondary())
                              toParent:outer];

    NSArray<NSNumber *> *holdRates = @[ @1.5, @2.0, @2.5, @3.0 ];
    NSArray<NSString *> *holdTitles = @[ @"1.5×", @"2×", @"2.5×", @"3×" ];
    UIStackView *holdRow = [[UIStackView alloc] initWithFrame:CGRectZero];
    holdRow.axis = UILayoutConstraintAxisHorizontal;
    holdRow.spacing = 8.0;
    holdRow.distribution = UIStackViewDistributionFillEqually;

    for (NSUInteger i = 0; i < holdRates.count; i++) {
        BOOL active = fabs(holdRate - holdRates[i].doubleValue) < 0.05;
        KyoTokSpringButton *btn = [KyoTokSpringButton buttonWithType:UIButtonTypeCustom];
        btn.tag = (NSInteger)i;
        btn.layer.cornerCurve = kCACornerCurveContinuous;
        btn.layer.cornerRadius = 10.0;
        btn.backgroundColor = active ? accent : [UIColor colorWithWhite:1.0 alpha:0.08];
        [btn setTitle:holdTitles[i] forState:UIControlStateNormal];
        [btn setTitleColor:(active ? KyoTokInkOnAccent(accent) : KyoTokTextPrimary()) forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:13.5
                                                               weight:(active ? UIFontWeightSemibold : UIFontWeightMedium)];
        [btn.heightAnchor constraintEqualToConstant:34.0].active = YES;
        [btn addTarget:self action:@selector(handleHoldSpeedChipTap:) forControlEvents:UIControlEventTouchUpInside];
        [holdRow addArrangedSubview:btn];
    }
    [outer addArrangedSubview:holdRow];

    [NSLayoutConstraint activateConstraints:@[
        [outer.topAnchor constraintEqualToAnchor:card.topAnchor constant:12.0],
        [outer.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:12.0],
        [outer.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-12.0],
        [outer.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-12.0],
    ]];
    [self.contentStack addArrangedSubview:card];
}

static UIColor *KyoTokUIColorFromHex(uint32_t hex) {
    return [UIColor colorWithRed:(CGFloat)((hex >> 16) & 0xFF) / 255.0
                           green:(CGFloat)((hex >> 8) & 0xFF) / 255.0
                            blue:(CGFloat)(hex & 0xFF) / 255.0
                           alpha:1.0];
}

static UIColor *KyoTokVisualStreakBadgeColor(NSInteger days) {
    if (days >= 200) return KyoTokUIColorFromHex(0xA656FF);
    if (days >= 100) return KyoTokUIColorFromHex(0xFD21F6);
    if (days >= 30)  return KyoTokUIColorFromHex(0xFF3054);
    if (days >= 10)  return KyoTokUIColorFromHex(0xFF480F);
    return KyoTokUIColorFromHex(0xFF6613);
}

static UIImage *KyoTokGradientBarImage(NSArray<NSNumber *> *hexColors, CGSize size) {
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
    fmt.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size format:fmt];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        NSMutableArray *colors = [NSMutableArray arrayWithCapacity:hexColors.count];
        for (NSNumber *n in hexColors) {
            [colors addObject:(__bridge id)KyoTokUIColorFromHex((uint32_t)n.unsignedLongLongValue).CGColor];
        }
        if (colors.count == 1) [colors addObject:colors.firstObject];
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGGradientRef grad = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, NULL);
        CGColorSpaceRelease(cs);
        if (!grad) return;
        CGContextDrawLinearGradient(ctx.CGContext, grad,
                                    CGPointMake(0.0, 0.0),
                                    CGPointMake(size.width, 0.0),
                                    kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);
        CGGradientRelease(grad);
    }];
}

static NSString *KyoTokPreviewDisplayName(void) {
    Class svcCls = objc_getClass("AWEUserService");
    SEL sharedSel = NSSelectorFromString(@"sharedService");
    SEL userSel = NSSelectorFromString(@"currentLoginUser");
    if (svcCls && [svcCls respondsToSelector:sharedSel]) {
        @try {
            id svc = ((id (*)(id, SEL))[svcCls methodForSelector:sharedSel])(svcCls, sharedSel);
            if (svc && [svc respondsToSelector:userSel]) {
                id me = ((id (*)(id, SEL))[svc methodForSelector:userSel])(svc, userSel);
                if (me && [me respondsToSelector:NSSelectorFromString(@"nickname")]) {
                    id nick = [me valueForKey:@"nickname"];
                    if ([nick isKindOfClass:[NSString class]] && [(NSString *)nick length] > 0) {
                        return (NSString *)nick;
                    }
                }
            }
        } @catch (__unused NSException *ex) {}
    }
    return @"@kyotok";
}

- (void)addVisualStreaksCard {
    NSInteger days = [KyoTokSettings visualStreakDays];
    UIColor *levelColor = KyoTokVisualStreakBadgeColor(days);
    BOOL enabled = [KyoTokSettings boolForKey:@"visual_streaks"];
    NSString *mode = [KyoTokSettings visualStreakMode];

    KyoTokCardView *card = [[KyoTokCardView alloc] initWithFrame:CGRectZero];
    UIStackView *outer = [[UIStackView alloc] initWithFrame:CGRectZero];
    outer.axis = UILayoutConstraintAxisVertical;
    outer.spacing = 10.0;
    outer.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:outer];

    [self addPickerCardHeaderWithTitle:KyoTokL(@"Визуальные огоньки", @"Visual Streaks")
                            activeName:[NSString stringWithFormat:@"🔥 %ld", (long)days]
                           activeColor:(enabled ? levelColor : KyoTokTextSecondary())
                              toParent:outer];

    NSArray<NSNumber *> *presets = @[ @7, @30, @100, @365, @999 ];
    UIStackView *chipRow = [[UIStackView alloc] initWithFrame:CGRectZero];
    chipRow.axis = UILayoutConstraintAxisHorizontal;
    chipRow.spacing = 6.0;
    chipRow.distribution = UIStackViewDistributionFillEqually;

    BOOL matchedPreset = NO;
    for (NSUInteger i = 0; i < presets.count; i++) {
        NSInteger p = presets[i].integerValue;
        BOOL active = (days == p);
        if (active) matchedPreset = YES;
        KyoTokSpringButton *btn = [KyoTokSpringButton buttonWithType:UIButtonTypeCustom];
        btn.tag = (NSInteger)i;
        btn.layer.cornerCurve = kCACornerCurveContinuous;
        btn.layer.cornerRadius = 10.0;
        btn.backgroundColor = active ? levelColor : [UIColor colorWithWhite:1.0 alpha:0.08];
        [btn setTitle:[NSString stringWithFormat:@"%ld", (long)p] forState:UIControlStateNormal];
        [btn setTitleColor:(active ? KyoTokInkOnAccent(levelColor) : KyoTokTextPrimary()) forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:12.5
                                                               weight:(active ? UIFontWeightBold : UIFontWeightMedium)];
        [btn.heightAnchor constraintEqualToConstant:34.0].active = YES;
        [btn addTarget:self action:@selector(handleVisualStreakDaysTap:) forControlEvents:UIControlEventTouchUpInside];
        [chipRow addArrangedSubview:btn];
    }
    KyoTokSpringButton *customBtn = [KyoTokSpringButton buttonWithType:UIButtonTypeCustom];
    customBtn.tag = 99;
    customBtn.layer.cornerCurve = kCACornerCurveContinuous;
    customBtn.layer.cornerRadius = 10.0;
    customBtn.backgroundColor = !matchedPreset ? levelColor : [UIColor colorWithWhite:1.0 alpha:0.08];
    [customBtn setTitle:(!matchedPreset ? [NSString stringWithFormat:@"%ld", (long)days] : @"…")
               forState:UIControlStateNormal];
    [customBtn setTitleColor:(!matchedPreset ? KyoTokInkOnAccent(levelColor) : KyoTokTextPrimary())
                    forState:UIControlStateNormal];
    customBtn.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:12.5 weight:UIFontWeightSemibold];
    [customBtn.heightAnchor constraintEqualToConstant:34.0].active = YES;
    [customBtn addTarget:self action:@selector(handleVisualStreakDaysTap:) forControlEvents:UIControlEventTouchUpInside];
    [chipRow addArrangedSubview:customBtn];
    [outer addArrangedSubview:chipRow];

    NSInteger modeIdx = [mode isEqualToString:@"existing"] ? 1 : 0;
    [outer addArrangedSubview:[self buildChipSelectorWithTitle:KyoTokL(@"Отображение", @"Display Mode")
                                                        labels:@[ KyoTokL(@"Все чаты", @"All Chats"),
                                                                  KyoTokL(@"Только активные", @"Existing Only") ]
                                                 selectedIndex:modeIdx
                                                        action:@selector(handleVisualStreakModeTap:)]];

    [NSLayoutConstraint activateConstraints:@[
        [outer.topAnchor constraintEqualToAnchor:card.topAnchor constant:12.0],
        [outer.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:12.0],
        [outer.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-12.0],
        [outer.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-12.0],
    ]];
    [self.contentStack addArrangedSubview:card];
}

- (void)addNickGradientPickerCard {
    KyoTokNickGradientOption *active = [KyoTokSettings activeNickGradientOption];
    NSArray<KyoTokNickGradientOption *> *presets = [KyoTokSettings allNickGradients];
    BOOL enabled = [KyoTokSettings boolForKey:@"nick_gradient"];
    NSString *scope = [KyoTokSettings nickGradientScope];
    UIColor *accent = KyoTokAccentColor();
    UIColor *activeTint = KyoTokUIColorFromHex((uint32_t)active.hexColors.firstObject.unsignedLongLongValue);

    KyoTokCardView *card = [[KyoTokCardView alloc] initWithFrame:CGRectZero];
    UIStackView *outer = [[UIStackView alloc] initWithFrame:CGRectZero];
    outer.axis = UILayoutConstraintAxisVertical;
    outer.spacing = 10.0;
    outer.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:outer];

    [self addPickerCardHeaderWithTitle:KyoTokL(@"Градиент ников", @"Nickname Gradient")
                            activeName:active.name
                           activeColor:(enabled ? activeTint : KyoTokTextSecondary())
                              toParent:outer];

    // Live gradient nickname preview pill.
    UIView *previewPill = [[UIView alloc] initWithFrame:CGRectZero];
    previewPill.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.06];
    previewPill.layer.cornerCurve = kCACornerCurveContinuous;
    previewPill.layer.cornerRadius = 11.0;
    previewPill.layer.borderWidth = 0.5;
    previewPill.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.12].CGColor;
    [previewPill.heightAnchor constraintEqualToConstant:38.0].active = YES;

    NSString *sampleName = KyoTokPreviewDisplayName();
    UIFont *sampleFont = KyoTokRoundedFont(16.0, UIFontWeightBold);
    CGFloat sampleW = MAX(40.0, MIN(280.0, ceil([sampleName sizeWithAttributes:@{ NSFontAttributeName: sampleFont }].width)));
    UIImage *txtGradImg = KyoTokGradientBarImage(active.hexColors, CGSizeMake(sampleW, 2.0));
    UILabel *previewLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    previewLabel.text = sampleName;
    previewLabel.font = sampleFont;
    previewLabel.textAlignment = NSTextAlignmentCenter;
    previewLabel.textColor = txtGradImg ? [UIColor colorWithPatternImage:txtGradImg] : KyoTokTextPrimary();
    previewLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [previewPill addSubview:previewLabel];
    [NSLayoutConstraint activateConstraints:@[
        [previewLabel.centerXAnchor constraintEqualToAnchor:previewPill.centerXAnchor],
        [previewLabel.centerYAnchor constraintEqualToAnchor:previewPill.centerYAnchor],
        [previewLabel.widthAnchor constraintLessThanOrEqualToConstant:280.0],
        [previewLabel.widthAnchor constraintEqualToConstant:sampleW],
    ]];
    [outer addArrangedSubview:previewPill];

    UIStackView *grid = [[UIStackView alloc] initWithFrame:CGRectZero];
    grid.axis = UILayoutConstraintAxisVertical;
    grid.spacing = 6.0;

    const NSUInteger perRow = 4;
    for (NSUInteger rowStart = 0; rowStart < presets.count; rowStart += perRow) {
        UIStackView *row = [[UIStackView alloc] initWithFrame:CGRectZero];
        row.axis = UILayoutConstraintAxisHorizontal;
        row.spacing = 6.0;
        row.distribution = UIStackViewDistributionFillEqually;

        for (NSUInteger col = 0; col < perRow; col++) {
            NSUInteger idx = rowStart + col;
            if (idx >= presets.count) {
                [row addArrangedSubview:[[UIView alloc] initWithFrame:CGRectZero]];
                continue;
            }
            KyoTokNickGradientOption *opt = presets[idx];
            BOOL selected = [opt.identifier isEqualToString:active.identifier];

            KyoTokSpringControl *tile = [[KyoTokSpringControl alloc] initWithFrame:CGRectZero];
            tile.tag = (NSInteger)idx;
            tile.layer.cornerCurve = kCACornerCurveContinuous;
            tile.layer.cornerRadius = 11.0;
            tile.backgroundColor = selected ? [accent colorWithAlphaComponent:0.18]
                                            : [UIColor colorWithWhite:1.0 alpha:0.05];
            tile.layer.borderWidth = selected ? 1.0 : 0.0;
            tile.layer.borderColor = selected ? [accent colorWithAlphaComponent:0.75].CGColor : nil;
            tile.isAccessibilityElement = YES;
            tile.accessibilityLabel = opt.name;
            tile.accessibilityValue = selected ? KyoTokL(@"Выбрано", @"Selected") : nil;
            tile.accessibilityTraits = UIAccessibilityTraitButton;
            [tile.heightAnchor constraintEqualToConstant:48.0].active = YES;
            [tile addTarget:self action:@selector(handleNickGradientTileTap:) forControlEvents:UIControlEventTouchUpInside];

            UIImageView *bar = [[UIImageView alloc] initWithImage:KyoTokGradientBarImage(opt.hexColors, CGSizeMake(48.0, 10.0))];
            bar.layer.cornerRadius = 5.0;
            bar.clipsToBounds = YES;
            bar.userInteractionEnabled = NO;
            bar.translatesAutoresizingMaskIntoConstraints = NO;
            [tile addSubview:bar];

            UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectZero];
            lbl.text = opt.name;
            lbl.font = [UIFont systemFontOfSize:10.0 weight:(selected ? UIFontWeightSemibold : UIFontWeightMedium)];
            lbl.textColor = selected ? KyoTokTextPrimary() : KyoTokTextSecondary();
            lbl.textAlignment = NSTextAlignmentCenter;
            lbl.adjustsFontSizeToFitWidth = YES;
            lbl.minimumScaleFactor = 0.72;
            lbl.userInteractionEnabled = NO;
            lbl.translatesAutoresizingMaskIntoConstraints = NO;
            [tile addSubview:lbl];

            [NSLayoutConstraint activateConstraints:@[
                [bar.topAnchor constraintEqualToAnchor:tile.topAnchor constant:9.0],
                [bar.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:8.0],
                [bar.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-8.0],
                [bar.heightAnchor constraintEqualToConstant:10.0],

                [lbl.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:3.0],
                [lbl.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-3.0],
                [lbl.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor constant:-7.0],
            ]];
            [row addArrangedSubview:tile];
        }
        [grid addArrangedSubview:row];
    }
    [outer addArrangedSubview:grid];

    BOOL custom = [active.identifier isEqualToString:@"custom"];
    KyoTokNavRow *customRow = [[KyoTokNavRow alloc] initWithSymbol:@"paintpalette"
                                                           title:KyoTokTr(@"Свои цвета") subtitle:nil
                                                           value:custom ? KyoTokL(@"Выбрано", @"Selected") : nil
                                                     valueActive:custom trailingSymbol:@"chevron.right" showSeparator:NO];
    [customRow addTarget:self action:@selector(handleCustomNickGradientTap) forControlEvents:UIControlEventTouchUpInside];
    [outer addArrangedSubview:customRow];

    NSInteger scopeIdx = [scope isEqualToString:@"mine"] ? 1 : 0;
    [outer addArrangedSubview:[self buildChipSelectorWithTitle:KyoTokL(@"Кому применять", @"Apply To")
                                                        labels:@[ KyoTokL(@"Все ники", @"All Nicknames"),
                                                                  KyoTokL(@"Только мой", @"Mine Only") ]
                                                 selectedIndex:scopeIdx
                                                        action:@selector(handleNickGradientScopeTap:)]];

    [NSLayoutConstraint activateConstraints:@[
        [outer.topAnchor constraintEqualToAnchor:card.topAnchor constant:12.0],
        [outer.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:12.0],
        [outer.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-12.0],
        [outer.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-12.0],
    ]];
    [self.contentStack addArrangedSubview:card];
}

- (void)addPrivacyActionsCard {
    KyoTokRegionOption *active = [KyoTokSettings activeRegionOverride];
    BOOL isCustom = (active != nil);
    NSString *regionVal = isCustom ? active.code : KyoTokL(@"Авто", @"Auto");

    KyoTokNavRow *regionRow = [[KyoTokNavRow alloc] initWithSymbol:@"globe"
                                                             title:KyoTokL(@"Регион ленты", @"Feed Region")
                                                          subtitle:(isCustom ? active.name : KyoTokL(@"По умолчанию (системный)", @"System default (anti-RU)"))
                                                             value:regionVal
                                                       valueActive:isCustom
                                                    trailingSymbol:@"chevron.right"
                                                     showSeparator:YES];
    [regionRow addTarget:self action:@selector(openRegionPicker:) forControlEvents:UIControlEventTouchUpInside];

    KyoTokNavRow *streakRow = [[KyoTokNavRow alloc] initWithSymbol:@"flame"
                                                             title:KyoTokL(@"Стик для огоньков", @"Streak Sticker")
                                                          subtitle:KyoTokL(@"Эмодзи или стикер из TikTok", @"TikTok fire, custom text or sticker")
                                                             value:[KyoTokSettings streakSummary]
                                                       valueActive:[KyoTokSettings boolForKey:@"auto_streak"]
                                                    trailingSymbol:@"chevron.right"
                                                     showSeparator:YES];
    [streakRow addTarget:self action:@selector(openStreakStickerPicker:) forControlEvents:UIControlEventTouchUpInside];

    NSUInteger sentToday = [KyoTokSettings streakSentTodayCount];
    NSString *sentSub = sentToday > 0
        ? [NSString stringWithFormat:KyoTokL(@"Отправлено сегодня: %lu", @"Sent today: %lu"), (unsigned long)sentToday]
        : KyoTokL(@"Проверить и отправить сейчас", @"Check and send now");
    KyoTokNavRow *renewRow = [[KyoTokNavRow alloc] initWithSymbol:@"paperplane"
                                                            title:KyoTokL(@"Продлить огоньки сейчас", @"Renew Streaks Now")
                                                         subtitle:sentSub
                                                            value:nil
                                                      valueActive:NO
                                                   trailingSymbol:@"arrow.clockwise"
                                                    showSeparator:YES];
    [renewRow addTarget:self action:@selector(handleRenewStreaksNowTap) forControlEvents:UIControlEventTouchUpInside];

    KyoTokNavRow *readRow = [[KyoTokNavRow alloc] initWithSymbol:@"envelope.open"
                                                           title:KyoTokL(@"Прочитать все чаты", @"Mark All Chats Read")
                                                        subtitle:KyoTokL(@"Снять непрочитанные счётчики", @"Clear all unread badges")
                                                           value:nil
                                                     valueActive:NO
                                                  trailingSymbol:@"checkmark.circle"
                                                   showSeparator:NO];
    [readRow addTarget:self action:@selector(handleMarkAllReadTap) forControlEvents:UIControlEventTouchUpInside];

    UIView *card = [self buildGroupCardWithViews:@[ regionRow, streakRow, renewRow, readRow ]];
    [self.contentStack addArrangedSubview:card];
}

- (UIImage *)loadBundleIconImage:(NSString *)fileName {
    if (fileName.length == 0) return nil;
    NSString *fullPath = [NSBundle.mainBundle.bundlePath stringByAppendingPathComponent:fileName];
    UIImage *img = [UIImage imageWithContentsOfFile:fullPath];
    if (!img) {
        NSString *base = [fileName stringByDeletingPathExtension];
        NSString *ext = [fileName pathExtension];
        NSString *resPath = [NSBundle.mainBundle pathForResource:base ofType:ext];
        if (resPath) img = [UIImage imageWithContentsOfFile:resPath];
    }
    return img;
}

- (void)addAppIconPickerCard {
    NSArray<KyoTokAppIconOption *> *icons = [KyoTokSettings allAppIcons];
    // Rely on persisted selection updated inside setAlternateIconName's completion handler;
    // UIApplication.alternateIconName can remain stale right after switching on iOS 26/27.
    KyoTokAppIconOption *active = [KyoTokSettings activeAppIconOption];
    UIColor *accent = KyoTokAccentColor();
    UIColor *checkInk = KyoTokInkOnAccent(accent);

    KyoTokCardView *card = [[KyoTokCardView alloc] initWithFrame:CGRectZero];
    UIStackView *outer = [[UIStackView alloc] initWithFrame:CGRectZero];
    outer.axis = UILayoutConstraintAxisVertical;
    outer.spacing = 10.0;
    outer.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:outer];

    [self addPickerCardHeaderWithTitle:KyoTokL(@"Иконка приложения", @"App Icon")
                            activeName:active.name
                           activeColor:accent
                              toParent:outer];

    UIStackView *grid = [[UIStackView alloc] initWithFrame:CGRectZero];
    grid.axis = UILayoutConstraintAxisVertical;
    grid.spacing = 6.0;

    NSUInteger perRow = 5;
    for (NSUInteger rowStart = 0; rowStart < icons.count; rowStart += perRow) {
        UIStackView *row = [[UIStackView alloc] initWithFrame:CGRectZero];
        row.axis = UILayoutConstraintAxisHorizontal;
        row.spacing = 6.0;
        row.distribution = UIStackViewDistributionFillEqually;

        for (NSUInteger col = 0; col < perRow; col++) {
            NSUInteger idx = rowStart + col;
            if (idx >= icons.count) {
                UIView *spacer = [[UIView alloc] initWithFrame:CGRectZero];
                [row addArrangedSubview:spacer];
                continue;
            }
            KyoTokAppIconOption *opt = icons[idx];
            BOOL selected = [opt.identifier isEqualToString:active.identifier];

            KyoTokSpringControl *tile = [[KyoTokSpringControl alloc] initWithFrame:CGRectZero];
            tile.tag = (NSInteger)idx;
            tile.layer.cornerCurve = kCACornerCurveContinuous;
            tile.layer.cornerRadius = 13.0;
            tile.backgroundColor = selected ? [accent colorWithAlphaComponent:0.20]
                                            : [UIColor colorWithWhite:1.0 alpha:0.05];
            tile.layer.borderWidth = selected ? 1.2 : 0.0;
            tile.layer.borderColor = selected ? [accent colorWithAlphaComponent:0.80].CGColor : nil;
            tile.isAccessibilityElement = YES;
            tile.accessibilityLabel = [NSString stringWithFormat:KyoTokL(@"Иконка %@", @"Icon %@"), opt.name];
            tile.accessibilityValue = selected ? KyoTokL(@"Выбрана", @"Selected") : nil;
            tile.accessibilityTraits = UIAccessibilityTraitButton;
            [tile.heightAnchor constraintEqualToConstant:74.0].active = YES;
            [tile addTarget:self action:@selector(handleAppIconTileTap:) forControlEvents:UIControlEventTouchUpInside];

            UIView *iconFrame = [[UIView alloc] initWithFrame:CGRectZero];
            iconFrame.userInteractionEnabled = NO;
            iconFrame.translatesAutoresizingMaskIntoConstraints = NO;
            iconFrame.layer.cornerCurve = kCACornerCurveContinuous;
            iconFrame.layer.cornerRadius = 10.5;
            iconFrame.layer.masksToBounds = YES;
            iconFrame.layer.borderWidth = 0.5;
            iconFrame.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.18].CGColor;
            iconFrame.backgroundColor = [UIColor colorWithRed:0.07 green:0.08 blue:0.10 alpha:1.0];
            [tile addSubview:iconFrame];

            UIImageView *imgView = [[UIImageView alloc] initWithImage:[self loadBundleIconImage:opt.previewFileName]];
            imgView.contentMode = UIViewContentModeScaleAspectFill;
            imgView.translatesAutoresizingMaskIntoConstraints = NO;
            [iconFrame addSubview:imgView];

            if (selected) {
                UIView *badge = [[UIView alloc] initWithFrame:CGRectZero];
                badge.userInteractionEnabled = NO;
                badge.translatesAutoresizingMaskIntoConstraints = NO;
                badge.backgroundColor = accent;
                badge.layer.cornerRadius = 7.5;
                badge.layer.borderWidth = 1.5;
                badge.layer.borderColor = [UIColor colorWithRed:0.08 green:0.09 blue:0.11 alpha:0.95].CGColor;

                UIImageSymbolConfiguration *symCfg =
                    [UIImageSymbolConfiguration configurationWithPointSize:7.5 weight:UIImageSymbolWeightBold];
                UIImageView *check = [[UIImageView alloc]
                    initWithImage:[UIImage systemImageNamed:@"checkmark" withConfiguration:symCfg]];
                check.tintColor = checkInk;
                check.translatesAutoresizingMaskIntoConstraints = NO;
                [badge addSubview:check];
                [tile addSubview:badge];

                [NSLayoutConstraint activateConstraints:@[
                    [badge.widthAnchor constraintEqualToConstant:15.0],
                    [badge.heightAnchor constraintEqualToConstant:15.0],
                    [badge.topAnchor constraintEqualToAnchor:iconFrame.topAnchor constant:-3.5],
                    [badge.trailingAnchor constraintEqualToAnchor:iconFrame.trailingAnchor constant:3.5],
                    [check.centerXAnchor constraintEqualToAnchor:badge.centerXAnchor],
                    [check.centerYAnchor constraintEqualToAnchor:badge.centerYAnchor],
                ]];
            }

            UILabel *label = [[UILabel alloc] initWithFrame:CGRectZero];
            label.text = opt.name;
            label.font = [UIFont systemFontOfSize:9.5 weight:(selected ? UIFontWeightSemibold : UIFontWeightMedium)];
            label.textColor = selected ? KyoTokTextPrimary() : KyoTokTextSecondary();
            label.textAlignment = NSTextAlignmentCenter;
            label.adjustsFontSizeToFitWidth = YES;
            label.minimumScaleFactor = 0.68;
            label.lineBreakMode = NSLineBreakByTruncatingTail;
            label.userInteractionEnabled = NO;
            label.translatesAutoresizingMaskIntoConstraints = NO;
            [tile addSubview:label];

            [NSLayoutConstraint activateConstraints:@[
                [iconFrame.centerXAnchor constraintEqualToAnchor:tile.centerXAnchor],
                [iconFrame.topAnchor constraintEqualToAnchor:tile.topAnchor constant:8.0],
                [iconFrame.widthAnchor constraintEqualToConstant:44.0],
                [iconFrame.heightAnchor constraintEqualToConstant:44.0],

                [imgView.topAnchor constraintEqualToAnchor:iconFrame.topAnchor],
                [imgView.bottomAnchor constraintEqualToAnchor:iconFrame.bottomAnchor],
                [imgView.leadingAnchor constraintEqualToAnchor:iconFrame.leadingAnchor],
                [imgView.trailingAnchor constraintEqualToAnchor:iconFrame.trailingAnchor],

                [label.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:2.0],
                [label.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-2.0],
                [label.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor constant:-6.0],
            ]];

            [row addArrangedSubview:tile];
        }
        [grid addArrangedSubview:row];
    }
    [outer addArrangedSubview:grid];

    [NSLayoutConstraint activateConstraints:@[
        [outer.topAnchor constraintEqualToAnchor:card.topAnchor constant:12.0],
        [outer.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:8.0],
        [outer.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-8.0],
        [outer.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-10.0],
    ]];
    [self.contentStack addArrangedSubview:card];
}

- (void)addAvatarShapePickerCard {
    KyoTokAvatarShapeOption *active = [KyoTokSettings activeAvatarShapeOption];
    NSArray<KyoTokAvatarShapeOption *> *shapes = [KyoTokSettings allAvatarShapes];
    UIColor *accent = KyoTokAccentColor();

    KyoTokCardView *card = [[KyoTokCardView alloc] initWithFrame:CGRectZero];
    UIStackView *outer = [[UIStackView alloc] initWithFrame:CGRectZero];
    outer.axis = UILayoutConstraintAxisVertical;
    outer.spacing = 10.0;
    outer.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:outer];

    [self addPickerCardHeaderWithTitle:KyoTokL(@"Форма аватарок", @"Avatar Shape")
                            activeName:active.name
                           activeColor:accent
                              toParent:outer];

    // Two balanced rows: 4 on row 1, remaining centered on row 2 with identical tile width.
    UIStackView *gridStack = [[UIStackView alloc] initWithFrame:CGRectZero];
    gridStack.axis = UILayoutConstraintAxisVertical;
    gridStack.spacing = 6.0;

    UIStackView *row1 = [[UIStackView alloc] initWithFrame:CGRectZero];
    row1.axis = UILayoutConstraintAxisHorizontal;
    row1.spacing = 6.0;
    row1.distribution = UIStackViewDistributionFillEqually;

    UIStackView *row2 = [[UIStackView alloc] initWithFrame:CGRectZero];
    row2.axis = UILayoutConstraintAxisHorizontal;
    row2.spacing = 6.0;
    row2.distribution = UIStackViewDistributionFillEqually;
    row2.translatesAutoresizingMaskIntoConstraints = NO;

    UIView *row1FirstTile = nil;
    NSMutableArray<UIView *> *row2Tiles = [NSMutableArray array];
    NSUInteger firstRowCount = (shapes.count > 4) ? 4 : shapes.count;

    for (NSUInteger i = 0; i < shapes.count; i++) {
        KyoTokAvatarShapeOption *opt = shapes[i];
        BOOL selected = [opt.identifier isEqualToString:active.identifier];

        KyoTokSpringControl *tile = [[KyoTokSpringControl alloc] initWithFrame:CGRectZero];
        tile.tag = (NSInteger)i;
        tile.layer.cornerCurve = kCACornerCurveContinuous;
        tile.layer.cornerRadius = 12.0;
        tile.backgroundColor = selected ? [accent colorWithAlphaComponent:0.20]
                                        : [UIColor colorWithWhite:1.0 alpha:0.05];
        tile.layer.borderWidth = selected ? 1.0 : 0.0;
        tile.layer.borderColor = selected ? [accent colorWithAlphaComponent:0.75].CGColor : nil;
        tile.isAccessibilityElement = YES;
        tile.accessibilityLabel = opt.name;
        tile.accessibilityValue = selected ? @"Выбрано" : nil;
        tile.accessibilityTraits = UIAccessibilityTraitButton;
        [tile.heightAnchor constraintEqualToConstant:62.0].active = YES;
        [tile addTarget:self action:@selector(handleAvatarShapeTap:) forControlEvents:UIControlEventTouchUpInside];

        UIColor *fill = selected ? [accent colorWithAlphaComponent:0.38]
                                 : [UIColor colorWithWhite:1.0 alpha:0.16];
        UIColor *stroke = selected ? [UIColor whiteColor]
                                   : [UIColor colorWithWhite:1.0 alpha:0.56];
        KyoTokAvatarShapePreviewView *preview =
            [[KyoTokAvatarShapePreviewView alloc] initWithShapeID:opt.identifier
                                                        fillColor:fill
                                                      strokeColor:stroke];
        preview.translatesAutoresizingMaskIntoConstraints = NO;
        [tile addSubview:preview];

        UILabel *shapeLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        shapeLabel.text = opt.name;
        shapeLabel.font = [UIFont systemFontOfSize:10.0 weight:(selected ? UIFontWeightSemibold : UIFontWeightMedium)];
        shapeLabel.textColor = selected ? KyoTokTextPrimary() : KyoTokTextSecondary();
        shapeLabel.textAlignment = NSTextAlignmentCenter;
        shapeLabel.adjustsFontSizeToFitWidth = YES;
        shapeLabel.minimumScaleFactor = 0.72;
        shapeLabel.userInteractionEnabled = NO;
        shapeLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [tile addSubview:shapeLabel];

        [NSLayoutConstraint activateConstraints:@[
            [preview.centerXAnchor constraintEqualToAnchor:tile.centerXAnchor],
            [preview.topAnchor constraintEqualToAnchor:tile.topAnchor constant:8.0],
            [preview.widthAnchor constraintEqualToConstant:28.0],
            [preview.heightAnchor constraintEqualToConstant:28.0],

            [shapeLabel.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:3.0],
            [shapeLabel.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-3.0],
            [shapeLabel.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor constant:-7.0],
        ]];
        if (i < firstRowCount) {
            if (!row1FirstTile) row1FirstTile = tile;
            [row1 addArrangedSubview:tile];
        } else {
            [row2 addArrangedSubview:tile];
            [row2Tiles addObject:tile];
        }
    }
    [gridStack addArrangedSubview:row1];
    if (row2Tiles.count > 0) {
        UIView *row2Wrap = [[UIView alloc] initWithFrame:CGRectZero];
        [row2Wrap addSubview:row2];
        [gridStack addArrangedSubview:row2Wrap];
        [NSLayoutConstraint activateConstraints:@[
            [row2.centerXAnchor constraintEqualToAnchor:row2Wrap.centerXAnchor],
            [row2.topAnchor constraintEqualToAnchor:row2Wrap.topAnchor],
            [row2.bottomAnchor constraintEqualToAnchor:row2Wrap.bottomAnchor],
            [row2.leadingAnchor constraintGreaterThanOrEqualToAnchor:row2Wrap.leadingAnchor],
            [row2.trailingAnchor constraintLessThanOrEqualToAnchor:row2Wrap.trailingAnchor],
        ]];
        // Activate cross-row width constraints only after both rows share gridStack as ancestor.
        if (row1FirstTile) {
            for (UIView *t in row2Tiles) {
                [t.widthAnchor constraintEqualToAnchor:row1FirstTile.widthAnchor].active = YES;
            }
        }
    }
    [outer addArrangedSubview:gridStack];

    [NSLayoutConstraint activateConstraints:@[
        [outer.topAnchor constraintEqualToAnchor:card.topAnchor constant:12.0],
        [outer.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:8.0],
        [outer.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-8.0],
        [outer.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-10.0],
    ]];
    [self.contentStack addArrangedSubview:card];
}

- (void)addPetPickerCard {
    KyoTokPetOption *active = [KyoTokSettings activePetOption];
    NSArray<KyoTokPetOption *> *pets = [KyoTokSettings allPets];
    UIColor *accent = KyoTokAccentColor();

    KyoTokCardView *card = [[KyoTokCardView alloc] initWithFrame:CGRectZero];
    UIStackView *outer = [[UIStackView alloc] initWithFrame:CGRectZero];
    outer.axis = UILayoutConstraintAxisVertical;
    outer.spacing = 10.0;
    outer.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:outer];

    [self addPickerCardHeaderWithTitle:KyoTokL(@"Питомец", @"Pixel Pet")
                            activeName:active.name
                           activeColor:accent
                              toParent:outer];

    UIStackView *row = [[UIStackView alloc] initWithFrame:CGRectZero];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 6.0;
    row.distribution = UIStackViewDistributionFillEqually;

    for (NSUInteger i = 0; i < pets.count; i++) {
        KyoTokPetOption *opt = pets[i];
        BOOL selected = [opt.identifier isEqualToString:active.identifier];

        KyoTokSpringControl *tile = [[KyoTokSpringControl alloc] initWithFrame:CGRectZero];
        tile.tag = (NSInteger)i;
        tile.layer.cornerCurve = kCACornerCurveContinuous;
        tile.layer.cornerRadius = 12.0;
        tile.backgroundColor = selected ? [accent colorWithAlphaComponent:0.20]
                                        : [UIColor colorWithWhite:1.0 alpha:0.05];
        tile.layer.borderWidth = selected ? 1.0 : 0.0;
        tile.layer.borderColor = selected ? [accent colorWithAlphaComponent:0.75].CGColor : nil;
        tile.isAccessibilityElement = YES;
        tile.accessibilityLabel = opt.name;
        tile.accessibilityValue = selected ? @"Выбран" : nil;
        tile.accessibilityTraits = UIAccessibilityTraitButton;
        [tile.heightAnchor constraintEqualToConstant:66.0].active = YES;
        [tile addTarget:self action:@selector(handlePetTileTap:) forControlEvents:UIControlEventTouchUpInside];

        KyoTokPetPreviewView *preview = [[KyoTokPetPreviewView alloc] initWithPetID:opt.identifier];
        preview.translatesAutoresizingMaskIntoConstraints = NO;
        [tile addSubview:preview];

        UILabel *petLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        petLabel.text = opt.name;
        petLabel.font = [UIFont systemFontOfSize:10.5 weight:(selected ? UIFontWeightSemibold : UIFontWeightMedium)];
        petLabel.textColor = selected ? KyoTokTextPrimary() : KyoTokTextSecondary();
        petLabel.textAlignment = NSTextAlignmentCenter;
        petLabel.adjustsFontSizeToFitWidth = YES;
        petLabel.minimumScaleFactor = 0.65;
        petLabel.userInteractionEnabled = NO;
        petLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [tile addSubview:petLabel];

        [NSLayoutConstraint activateConstraints:@[
            [preview.centerXAnchor constraintEqualToAnchor:tile.centerXAnchor],
            [preview.topAnchor constraintEqualToAnchor:tile.topAnchor constant:8.0],
            [preview.widthAnchor constraintEqualToConstant:32.0],
            [preview.heightAnchor constraintEqualToConstant:32.0],

            [petLabel.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:2.0],
            [petLabel.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-2.0],
            [petLabel.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor constant:-6.0],
        ]];
        [row addArrangedSubview:tile];
    }
    [outer addArrangedSubview:row];

    [NSLayoutConstraint activateConstraints:@[
        [outer.topAnchor constraintEqualToAnchor:card.topAnchor constant:12.0],
        [outer.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:8.0],
        [outer.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-8.0],
        [outer.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-10.0],
    ]];
    [self.contentStack addArrangedSubview:card];
}

- (void)addProfileEffectPickerCard {
    KyoTokProfileEffectOption *active = [KyoTokSettings activeProfileEffectOption];
    NSArray<KyoTokProfileEffectOption *> *effects = [KyoTokSettings allProfileEffects];
    UIColor *accent = KyoTokAccentColor();

    KyoTokCardView *card = [[KyoTokCardView alloc] initWithFrame:CGRectZero];
    UIStackView *outer = [[UIStackView alloc] initWithFrame:CGRectZero];
    outer.axis = UILayoutConstraintAxisVertical;
    outer.spacing = 10.0;
    outer.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:outer];

    [self addPickerCardHeaderWithTitle:KyoTokL(@"Эффект профиля", @"Profile Effect")
                            activeName:active.name
                           activeColor:accent
                              toParent:outer];

    UIStackView *grid = [[UIStackView alloc] initWithFrame:CGRectZero];
    grid.axis = UILayoutConstraintAxisVertical;
    grid.spacing = 6.0;

    UIImageSymbolConfiguration *symCfg =
        [UIImageSymbolConfiguration configurationWithPointSize:16.5 weight:UIImageSymbolWeightMedium];
    const NSUInteger perRow = 4;
    for (NSUInteger rowStart = 0; rowStart < effects.count; rowStart += perRow) {
        UIStackView *row = [[UIStackView alloc] initWithFrame:CGRectZero];
        row.axis = UILayoutConstraintAxisHorizontal;
        row.spacing = 6.0;
        row.distribution = UIStackViewDistributionFillEqually;

        for (NSUInteger col = 0; col < perRow; col++) {
            NSUInteger idx = rowStart + col;
            if (idx >= effects.count) {
                [row addArrangedSubview:[[UIView alloc] initWithFrame:CGRectZero]];
                continue;
            }
            KyoTokProfileEffectOption *opt = effects[idx];
            BOOL selected = [opt.identifier isEqualToString:active.identifier];

            KyoTokSpringControl *tile = [[KyoTokSpringControl alloc] initWithFrame:CGRectZero];
            tile.tag = (NSInteger)idx;
            tile.layer.cornerCurve = kCACornerCurveContinuous;
            tile.layer.cornerRadius = 12.0;
            tile.backgroundColor = selected ? [accent colorWithAlphaComponent:0.20]
                                            : [UIColor colorWithWhite:1.0 alpha:0.05];
            tile.layer.borderWidth = selected ? 1.0 : 0.0;
            tile.layer.borderColor = selected ? [accent colorWithAlphaComponent:0.75].CGColor : nil;
            tile.isAccessibilityElement = YES;
            tile.accessibilityLabel = [NSString stringWithFormat:KyoTokL(@"Эффект %@", @"Effect %@"), opt.name];
            tile.accessibilityValue = selected ? KyoTokL(@"Выбрано", @"Selected") : nil;
            tile.accessibilityTraits = UIAccessibilityTraitButton;
            [tile.heightAnchor constraintEqualToConstant:60.0].active = YES;
            [tile addTarget:self action:@selector(handleProfileEffectTileTap:) forControlEvents:UIControlEventTouchUpInside];

            UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:opt.symbol withConfiguration:symCfg]];
            icon.contentMode = UIViewContentModeScaleAspectFit;
            icon.tintColor = selected ? accent : KyoTokTextSecondary();
            icon.userInteractionEnabled = NO;
            icon.translatesAutoresizingMaskIntoConstraints = NO;
            [tile addSubview:icon];

            UILabel *label = [[UILabel alloc] initWithFrame:CGRectZero];
            label.text = opt.name;
            label.font = [UIFont systemFontOfSize:10.0 weight:(selected ? UIFontWeightSemibold : UIFontWeightMedium)];
            label.textColor = selected ? KyoTokTextPrimary() : KyoTokTextSecondary();
            label.textAlignment = NSTextAlignmentCenter;
            label.adjustsFontSizeToFitWidth = YES;
            label.minimumScaleFactor = 0.72;
            label.userInteractionEnabled = NO;
            label.translatesAutoresizingMaskIntoConstraints = NO;
            [tile addSubview:label];

            [NSLayoutConstraint activateConstraints:@[
                [icon.centerXAnchor constraintEqualToAnchor:tile.centerXAnchor],
                [icon.topAnchor constraintEqualToAnchor:tile.topAnchor constant:10.0],
                [icon.widthAnchor constraintEqualToConstant:22.0],
                [icon.heightAnchor constraintEqualToConstant:22.0],

                [label.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:2.0],
                [label.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-2.0],
                [label.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor constant:-7.0],
            ]];
            [row addArrangedSubview:tile];
        }
        [grid addArrangedSubview:row];
    }
    [outer addArrangedSubview:grid];

    [NSLayoutConstraint activateConstraints:@[
        [outer.topAnchor constraintEqualToAnchor:card.topAnchor constant:12.0],
        [outer.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:8.0],
        [outer.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-8.0],
        [outer.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-10.0],
    ]];
    [self.contentStack addArrangedSubview:card];
}

- (void)addAccentPickerCard {
    KyoTokAccentOption *active = [KyoTokSettings activeAccentOption];
    NSArray<KyoTokAccentOption *> *accents = [KyoTokSettings allAccents];

    KyoTokCardView *card = [[KyoTokCardView alloc] initWithFrame:CGRectZero];
    UIStackView *outer = [[UIStackView alloc] initWithFrame:CGRectZero];
    outer.axis = UILayoutConstraintAxisVertical;
    outer.spacing = 12.0;
    outer.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:outer];

    [self addPickerCardHeaderWithTitle:KyoTokL(@"Акцент", @"Accent Color")
                            activeName:active.name
                           activeColor:KyoTokAccentColor()
                              toParent:outer];

    UIStackView *row = [[UIStackView alloc] initWithFrame:CGRectZero];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.distribution = UIStackViewDistributionEqualSpacing;
    row.alignment = UIStackViewAlignmentCenter;

    for (NSUInteger i = 0; i < accents.count; i++) {
        KyoTokAccentOption *opt = accents[i];
        BOOL isSelected = [opt.identifier isEqualToString:active.identifier];
        UIColor *swatchColor = [UIColor colorWithRed:opt.red green:opt.green blue:opt.blue alpha:1.0];

        KyoTokSpringButton *btn = [KyoTokSpringButton buttonWithType:UIButtonTypeCustom];
        btn.tag = (NSInteger)i;
        btn.backgroundColor = swatchColor;
        btn.layer.cornerRadius = 16.0;
        btn.layer.borderWidth = isSelected ? 2.0 : 0.5;
        btn.layer.borderColor = isSelected
            ? [UIColor whiteColor].CGColor
            : [UIColor colorWithWhite:1.0 alpha:0.22].CGColor;
        btn.accessibilityLabel = opt.name;
        btn.accessibilityValue = isSelected ? KyoTokL(@"Выбран", @"Selected") : nil;
        [btn.widthAnchor constraintEqualToConstant:32.0].active = YES;
        [btn.heightAnchor constraintEqualToConstant:32.0].active = YES;
        if (isSelected) {
            UIImageSymbolConfiguration *chkCfg =
                [UIImageSymbolConfiguration configurationWithPointSize:12.5 weight:UIImageSymbolWeightBold];
            [btn setImage:[UIImage systemImageNamed:@"checkmark" withConfiguration:chkCfg]
                 forState:UIControlStateNormal];
            btn.tintColor = KyoTokInkOnAccent(swatchColor);
        }
        [btn addTarget:self action:@selector(handleAccentSwatchTap:) forControlEvents:UIControlEventTouchUpInside];
        [row addArrangedSubview:btn];
    }
    [outer addArrangedSubview:row];

    [NSLayoutConstraint activateConstraints:@[
        [outer.topAnchor constraintEqualToAnchor:card.topAnchor constant:12.0],
        [outer.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14.0],
        [outer.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14.0],
        [outer.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-14.0],
    ]];
    [self.contentStack addArrangedSubview:card];
}

- (void)addLanguageCard {
    KyoTokCardView *card = [[KyoTokCardView alloc] initWithFrame:CGRectZero];
    UIStackView *outer = [[UIStackView alloc] initWithFrame:CGRectZero];
    outer.axis = UILayoutConstraintAxisVertical;
    outer.spacing = 10.0;
    outer.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:outer];

    NSInteger langIdx = [KyoTokSettings isRussianLanguage] ? 1 : 0;
    [outer addArrangedSubview:[self buildChipSelectorWithTitle:KyoTokL(@"Язык интерфейса", @"Interface Language")
                                                        labels:@[ @"🇺🇸 English", @"🇷🇺 Русский" ]
                                                 selectedIndex:langIdx
                                                        action:@selector(handleLanguageSegmentTap:)]];

    [NSLayoutConstraint activateConstraints:@[
        [outer.topAnchor constraintEqualToAnchor:card.topAnchor constant:12.0],
        [outer.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14.0],
        [outer.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14.0],
        [outer.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-14.0],
    ]];
    [self.contentStack addArrangedSubview:card];
}

- (void)addSystemActionsCard {
    UIView *infoRow = [[UIView alloc] initWithFrame:CGRectZero];
    UILabel *infoLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    infoLabel.text = [NSString stringWithFormat:KyoTokL(@"KyoTok %@ · TikTok %@ · %lu функций", @"KyoTok %@ · TikTok %@ · %lu features"),
                      [KyoTokSettings modVersion],
                      [KyoTokSettings tiktokVersion],
                      (unsigned long)[KyoTokSettings allItems].count];
    infoLabel.font = [UIFont monospacedDigitSystemFontOfSize:13.5 weight:UIFontWeightMedium];
    infoLabel.textColor = KyoTokTextSecondary();
    infoLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [infoRow addSubview:infoLabel];

    UIView *sep = [[UIView alloc] initWithFrame:CGRectZero];
    sep.backgroundColor = KyoTokHairlineColor();
    sep.translatesAutoresizingMaskIntoConstraints = NO;
    [infoRow addSubview:sep];

    [NSLayoutConstraint activateConstraints:@[
        [infoRow.heightAnchor constraintEqualToConstant:48.0],
        [infoLabel.leadingAnchor constraintEqualToAnchor:infoRow.leadingAnchor constant:KyoTokSpaceLG],
        [infoLabel.trailingAnchor constraintEqualToAnchor:infoRow.trailingAnchor constant:-KyoTokSpaceLG],
        [infoLabel.centerYAnchor constraintEqualToAnchor:infoRow.centerYAnchor],
        [sep.leadingAnchor constraintEqualToAnchor:infoRow.leadingAnchor constant:KyoTokSpaceLG],
        [sep.trailingAnchor constraintEqualToAnchor:infoRow.trailingAnchor],
        [sep.bottomAnchor constraintEqualToAnchor:infoRow.bottomAnchor],
        [sep.heightAnchor constraintEqualToConstant:KyoTokHairline()],
    ]];

    KyoTokNavRow *onboardingRow = [[KyoTokNavRow alloc] initWithSymbol:@"hand.wave"
                                                                 title:KyoTokL(@"Показать онбординг", @"Show Onboarding")
                                                              subtitle:KyoTokL(@"Экран приветствия и выбора языка", @"Welcome screen & language setup")
                                                                 value:nil
                                                           valueActive:NO
                                                        trailingSymbol:@"chevron.right"
                                                         showSeparator:YES];
    [onboardingRow addTarget:self action:@selector(handleShowOnboardingTap) forControlEvents:UIControlEventTouchUpInside];

    UIButton *resetButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [resetButton setTitle:KyoTokL(@"Сбросить все настройки", @"Reset All Settings") forState:UIControlStateNormal];
    [resetButton setTitleColor:[UIColor colorWithRed:1.0 green:0.38 blue:0.35 alpha:1.0] forState:UIControlStateNormal];
    resetButton.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium];
    [resetButton.heightAnchor constraintEqualToConstant:48.0].active = YES;
    [resetButton addTarget:self action:@selector(handleResetTap) forControlEvents:UIControlEventTouchUpInside];

    NSInteger limit = [KyoTokSettings screenTimeLimitMinutes];
    NSString *limitText = limit > 0 ? [NSString stringWithFormat:KyoTokTr(@"Дневной лимит: %ld мин"), (long)limit]
                                   : KyoTokTr(@"Дневной лимит выключен");
    KyoTokNavRow *usage = [[KyoTokNavRow alloc] initWithSymbol:@"hourglass" title:KyoTokTr(@"Экранное время сегодня")
                                                        subtitle:limitText value:KyoTokScreenTimeSummary()
                                                     valueActive:YES trailingSymbol:@"chevron.right" showSeparator:YES];
    [usage addTarget:self action:@selector(handleScreenTimeLimitTap) forControlEvents:UIControlEventTouchUpInside];
    self.screenTimeRow = usage;
    KyoTokNavRow *exportRow = [[KyoTokNavRow alloc] initWithSymbol:@"square.and.arrow.up"
        title:KyoTokTr(@"Экспорт настроек") subtitle:KyoTokTr(@"Поделиться резервной копией JSON")
        value:nil valueActive:NO trailingSymbol:@"chevron.right" showSeparator:YES];
    [exportRow addTarget:self action:@selector(handleSettingsExportTap:) forControlEvents:UIControlEventTouchUpInside];
    KyoTokNavRow *importRow = [[KyoTokNavRow alloc] initWithSymbol:@"square.and.arrow.down"
        title:KyoTokTr(@"Импорт настроек") subtitle:KyoTokTr(@"Восстановить из файла JSON")
        value:nil valueActive:NO trailingSymbol:@"chevron.right" showSeparator:YES];
    [importRow addTarget:self action:@selector(handleSettingsImportTap) forControlEvents:UIControlEventTouchUpInside];
    UIView *card = [self buildGroupCardWithViews:@[ usage, exportRow, importRow, infoRow, onboardingRow, resetButton ]];
    [self.contentStack addArrangedSubview:card];
}


@end
