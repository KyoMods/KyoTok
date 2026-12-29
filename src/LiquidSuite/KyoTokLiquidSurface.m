#import "KyoTokLiquidSuitePrivate.h"

#pragma mark - Shared AB override resolver (always-on + user-configurable)

static NSString * const KyoTokColorFlashConfigJSON =
    @"{\"support_selfie_light_adjust\":true,\"selfie_fill_light_persist_memory\":true,"
    @"\"selfie_fill_light_tab_memory\":true,\"selfie_fill_light_shutter_ring_shadow_order_fix\":true,"
    @"\"lazy_load_flash_front_scene\":true,\"auto_adjust_full_brightness\":true}";

id KyoTokLiquidSuiteOverrideForABKey(NSString *key) {
    if (![key isKindOfClass:[NSString class]] || key.length == 0) return nil;

    // Always-on camera selfie fill light (cannot be toggled off).
    if ([key isEqualToString:@"studio_selfie_fill_light_config"]) {
        return KyoTokColorFlashConfigJSON;
    }

    // Always-on profile background banner flags.
    if ([key isEqualToString:@"profile_enable_bg"] ||
        [key isEqualToString:@"profile_bg_in_allow_list"] ||
        [key isEqualToString:@"profile_bg_enable_consumption_group"]) {
        return @1;
    }

    // Always-on profile left-aligned header (cannot be toggled off).
    if ([key isEqualToString:@"profile_left_align"]) {
        return @1;
    }

    // Repost suite flags.
    if ([key isEqualToString:@"enable_self_repost"] &&
        ([KyoTokSettings boolForKey:@"own_repost"] || [KyoTokSettings boolForKey:@"auto_repost_own"])) {
        return @1;
    }
    if ([key isEqualToString:@"tt_repost_add_text"] && [KyoTokSettings boolForKey:@"repost_add_text"]) {
        return @1;
    }
    if ([key isEqualToString:@"tt_upvote_long_press_experiment"] &&
        [KyoTokSettings boolForKey:@"repost_long_press_like"]) {
        return @1;
    }
    if ([key isEqualToString:@"repost_support_digg"] &&
        ([KyoTokSettings boolForKey:@"repost_digg"] || [KyoTokSettings boolForKey:@"repost_interact"])) {
        return @1;
    }
    if ([KyoTokSettings boolForKey:@"repost_interact"]) {
        if ([key isEqualToString:@"repost_support_reply"] ||
            [key isEqualToString:@"repost_double_reply"] ||
            [key isEqualToString:@"repost_reply_mention"] ||
            [key isEqualToString:@"repost_public_interact"] ||
            [key isEqualToString:@"tt_comment_repost_interaction"] ||
            [key isEqualToString:@"friends_v3_repost_comment_input_enable"] ||
            [key isEqualToString:@"friends_tab_repost_mix_interaction_enable"] ||
            [key isEqualToString:@"friends_v3_enable_repost_interactive_info"] ||
            [key isEqualToString:@"repost_panel_quick_reply"] ||
            [key isEqualToString:@"repost_quick_reply"]) {
            return @1;
        }
    }
    if ([key isEqualToString:@"tt_repost_feed_filter_non_following"] &&
        [KyoTokSettings boolForKey:@"repost_filter_non_following"]) {
        return @1;
    }
    if ([key isEqualToString:@"repost_tag_avoid_dm_shared"] &&
        [KyoTokSettings boolForKey:@"repost_hide_dm_tag"]) {
        return @1;
    }
    // Only disable repost_support_reply under comment_repost when repost_interact is OFF.
    if ([KyoTokSettings boolForKey:@"comment_repost"]) {
        if ([key isEqualToString:@"tt_comment_repost"]) return @1;
        if ([key isEqualToString:@"repost_support_reply"] && ![KyoTokSettings boolForKey:@"repost_interact"]) return @0;
    }

    // Disable stacked video cards in DMs when requested.
    if ([KyoTokSettings boolForKey:@"disable_dm_video_stack"]) {
        if ([key isEqualToString:@"im_stacked_video_cards"] ||
            [key isEqualToString:@"im_stacked_display_for_public_shared_videos"]) {
            return @0;
        }
    }

    return nil;
}

#pragma mark - Safe KVC / Swift ivar helpers

id KyoTokSafeValue(id obj, NSString *key) {
    if (!obj || !key.length) return nil;
    SEL sel = NSSelectorFromString(key);
    if (![obj respondsToSelector:sel]) return nil;
    @try {
        return [obj valueForKey:key];
    } @catch (__unused NSException *exception) {
        return nil;
    }
}

id KyoTokReadObjectIvar(id obj, const char *name) {
    if (!obj || !name) return nil;
    Ivar ivar = class_getInstanceVariable(object_getClass(obj), name);
    if (!ivar) return nil;
    const char *type = ivar_getTypeEncoding(ivar);
    if (type && type[0] != '@' && type[0] != '\0') {
        void *raw = *(void **)((uint8_t *)(__bridge void *)obj + ivar_getOffset(ivar));
        if ((uintptr_t)raw < 0x100000 || ((uintptr_t)raw & 7)) return nil;
        id candidate = (__bridge id)raw;
        return [candidate isKindOfClass:[NSObject class]] ? candidate : nil;
    }
    return object_getIvar(obj, ivar);
}

#pragma mark - Native Liquid Glass surface helpers (reversible)

const void *KyoTokSuiteGlassViewKey = &KyoTokSuiteGlassViewKey;
static const void *KyoTokSuiteSavedStyleKey = &KyoTokSuiteSavedStyleKey;
const void *KyoTokSuiteClearedFillKey = &KyoTokSuiteClearedFillKey;
const void *KyoTokSuiteIsGlassTagKey = &KyoTokSuiteIsGlassTagKey;
static const void *KyoTokSuiteScrimViewKey = &KyoTokSuiteScrimViewKey;
static const void *KyoTokSuiteAppliedTintKey = &KyoTokSuiteAppliedTintKey;
static const void *KyoTokSettingsWasStyledKey = &KyoTokSettingsWasStyledKey;

BOOL KyoTokSuiteHasNativeGlass(void) {
    if (UIAccessibilityIsReduceTransparencyEnabled()) return NO;
    Class glassCls = NSClassFromString(@"UIGlassEffect");
    return glassCls != Nil && [glassCls respondsToSelector:@selector(effectWithStyle:)];
}

CGFloat KyoTokSuiteLuminance(UIColor *color) {
    CGFloat r = 0.0, g = 0.0, b = 0.0, a = 0.0;
    if (color && [color getRed:&r green:&g blue:&b alpha:&a]) {
        return 0.299 * r + 0.587 * g + 0.114 * b;
    }
    return 0.5;
}

UIColor *KyoTokSuiteActiveAccentColor(void) {
    KyoTokAccentOption *opt = [KyoTokSettings activeAccentOption];
    return [UIColor colorWithRed:opt.red green:opt.green blue:opt.blue alpha:1.0];
}

UIVisualEffect *KyoTokSuiteMakeGlassEffect(BOOL clearStyle, BOOL interactive, UIColor *tint) {
    if (UIAccessibilityIsReduceTransparencyEnabled()) return nil;
    Class glassCls = NSClassFromString(@"UIGlassEffect");
    if (glassCls && [glassCls respondsToSelector:@selector(effectWithStyle:)]) {
        NSInteger styleCode = clearStyle ? 1 : 0;
        UIVisualEffect *eff = [(Class<KyoTokSuiteGlassFactory>)glassCls effectWithStyle:styleCode];
        if (!eff && clearStyle) {
            eff = [(Class<KyoTokSuiteGlassFactory>)glassCls effectWithStyle:0];
        }
        if (eff) {
            if (interactive && [eff respondsToSelector:@selector(setInteractive:)]) {
                [(id<KyoTokSuiteGlassConfigurable>)eff setInteractive:YES];
            }
            if (tint && [eff respondsToSelector:@selector(setTintColor:)]) {
                [(id<KyoTokSuiteGlassConfigurable>)eff setTintColor:tint];
            }
            return eff;
        }
    }
    return [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark];
}

void KyoTokSaveViewStyleIfNeeded(UIView *view) {
    if (!view || objc_getAssociatedObject(view, KyoTokSuiteSavedStyleKey)) return;
    NSDictionary *snap = @{
        @"bg": view.backgroundColor ?: [NSNull null],
        @"bw": @(view.layer.borderWidth),
        @"bc": view.layer.borderColor ? (id)[UIColor colorWithCGColor:view.layer.borderColor] : [NSNull null],
        @"cr": @(view.layer.cornerRadius),
        @"masks": @(view.layer.masksToBounds),
    };
    objc_setAssociatedObject(view, KyoTokSuiteSavedStyleKey, snap, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

void KyoTokRestoreViewStyleIfNeeded(UIView *view) {
    if (!view) return;
    UIVisualEffectView *glass = objc_getAssociatedObject(view, KyoTokSuiteGlassViewKey);
    if (glass) {
        [glass removeFromSuperview];
        objc_setAssociatedObject(view, KyoTokSuiteGlassViewKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    NSDictionary *snap = objc_getAssociatedObject(view, KyoTokSuiteSavedStyleKey);
    if (snap) {
        id bg = snap[@"bg"];
        view.backgroundColor = (bg == [NSNull null]) ? nil : bg;
        view.layer.borderWidth = [snap[@"bw"] doubleValue];
        id bc = snap[@"bc"];
        view.layer.borderColor = (bc == [NSNull null]) ? nil : ((UIColor *)bc).CGColor;
        view.layer.cornerRadius = [snap[@"cr"] doubleValue];
        view.layer.masksToBounds = [snap[@"masks"] boolValue];
        objc_setAssociatedObject(view, KyoTokSuiteSavedStyleKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

void KyoTokUpdateGlassBackdropFrame(UIVisualEffectView *glass,
                                    CGRect frame,
                                    CGFloat cornerRadius,
                                    CACornerMask maskedCorners) {
    if (!glass) return;
    glass.frame = frame;
    glass.layer.cornerRadius = cornerRadius;
    glass.layer.maskedCorners = maskedCorners;
}

UIVisualEffectView *KyoTokApplyGlassBackdrop(UIView *host,
                                                    CGFloat cornerRadius,
                                                    CACornerMask maskedCorners,
                                                    BOOL clearStyle,
                                                    BOOL interactive,
                                                    UIColor *tint,
                                                    BOOL clearHostFill) {
    if (!host || CGRectGetWidth(host.bounds) < 20.0 || CGRectGetHeight(host.bounds) < 16.0) return nil;
    KyoTokSaveViewStyleIfNeeded(host);

    if (clearHostFill) {
        host.backgroundColor = [UIColor clearColor];
    }

    UIVisualEffectView *glass = objc_getAssociatedObject(host, KyoTokSuiteGlassViewKey);
    if (!glass) {
        glass = [[UIVisualEffectView alloc] initWithEffect:KyoTokSuiteMakeGlassEffect(clearStyle, interactive, tint)];
        glass.userInteractionEnabled = NO;
        glass.clipsToBounds = YES;
        glass.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        glass.layer.cornerCurve = kCACornerCurveContinuous;
        objc_setAssociatedObject(glass, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(glass, KyoTokSuiteAppliedTintKey, tint, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(host, KyoTokSuiteGlassViewKey, glass, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    } else {
        UIColor *prevTint = objc_getAssociatedObject(glass, KyoTokSuiteAppliedTintKey);
        BOOL sameTint = (prevTint == tint) || (prevTint && tint && [prevTint isEqual:tint]);
        if (!sameTint) {
            glass.effect = KyoTokSuiteMakeGlassEffect(clearStyle, interactive, tint);
            objc_setAssociatedObject(glass, KyoTokSuiteAppliedTintKey, tint, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
    if (glass.superview != host) {
        [host insertSubview:glass atIndex:0];
    } else if (host.subviews.firstObject != glass) {
        [host sendSubviewToBack:glass];
    }
    glass.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    KyoTokUpdateGlassBackdropFrame(glass, host.bounds, cornerRadius, maskedCorners);
    if (!KyoTokSuiteHasNativeGlass()) {
        glass.backgroundColor = tint ?: [UIColor colorWithWhite:0.08 alpha:0.28];
    }
    return glass;
}

// Smoked frosted material for wide sheets, drawers, and settings pages:
// always blurs cleanly on iOS 16-27.2.1 regardless of system Clear vs Tinted Liquid Glass mode.
UIVisualEffectView *KyoTokApplySmokedSheetBackdrop(UIView *host,
                                                          CGFloat cornerRadius,
                                                          CACornerMask maskedCorners,
                                                          BOOL lightMode,
                                                          CGFloat scrimAlpha,
                                                          BOOL clearHostFill) {
    if (!host || CGRectGetWidth(host.bounds) < 24.0 || CGRectGetHeight(host.bounds) < 24.0) return nil;
    KyoTokSaveViewStyleIfNeeded(host);
    if (clearHostFill) {
        host.backgroundColor = [UIColor clearColor];
    }
    UIVisualEffectView *glass = objc_getAssociatedObject(host, KyoTokSuiteGlassViewKey);
    UIBlurEffectStyle blurStyle = lightMode
        ? UIBlurEffectStyleSystemThickMaterialLight
        : UIBlurEffectStyleSystemThickMaterialDark;
    if (!glass) {
        UIVisualEffect *eff = UIAccessibilityIsReduceTransparencyEnabled()
            ? nil
            : [UIBlurEffect effectWithStyle:blurStyle];
        glass = [[UIVisualEffectView alloc] initWithEffect:eff];
        glass.userInteractionEnabled = NO;
        glass.clipsToBounds = YES;
        glass.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        glass.layer.cornerCurve = kCACornerCurveContinuous;
        objc_setAssociatedObject(glass, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(host, KyoTokSuiteGlassViewKey, glass, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        UIView *scrim = [[UIView alloc] initWithFrame:glass.contentView.bounds];
        scrim.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        scrim.userInteractionEnabled = NO;
        objc_setAssociatedObject(scrim, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(glass, KyoTokSuiteScrimViewKey, scrim, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [glass.contentView addSubview:scrim];
    }
    glass.overrideUserInterfaceStyle = lightMode ? UIUserInterfaceStyleLight : UIUserInterfaceStyleDark;
    UIView *scrim = objc_getAssociatedObject(glass, KyoTokSuiteScrimViewKey);
    if (UIAccessibilityIsReduceTransparencyEnabled()) {
        scrim.backgroundColor = lightMode
            ? [UIColor colorWithRed:0.95 green:0.955 blue:0.97 alpha:0.96]
            : [UIColor colorWithRed:0.06 green:0.065 blue:0.08 alpha:0.96];
    } else {
        scrim.backgroundColor = lightMode
            ? [UIColor colorWithWhite:1.0 alpha:MIN(0.65, scrimAlpha)]
            : [UIColor colorWithRed:0.035 green:0.04 blue:0.055 alpha:scrimAlpha];
    }
    if (glass.superview != host) {
        [host insertSubview:glass atIndex:0];
    } else if (host.subviews.firstObject != glass) {
        [host sendSubviewToBack:glass];
    }
    glass.frame = host.bounds;
    glass.layer.cornerRadius = cornerRadius;
    glass.layer.maskedCorners = maskedCorners;
    return glass;
}

static BOOL KyoTokIsWideOpaqueFill(UIView *view, CGSize refSize) {
    if (!view || objc_getAssociatedObject(view, KyoTokSuiteIsGlassTagKey)) return NO;
    if ([view isKindOfClass:[UILabel class]] ||
        [view isKindOfClass:[UIImageView class]] ||
        [view isKindOfClass:[UIControl class]] ||
        [view isKindOfClass:[UIVisualEffectView class]] ||
        [view isKindOfClass:[UITextView class]]) {
        return NO;
    }
    UIColor *bg = view.backgroundColor;
    if (!bg || CGColorGetAlpha(bg.CGColor) < 0.88) return NO;
    return (CGRectGetWidth(view.bounds) >= refSize.width * 0.88 &&
            CGRectGetHeight(view.bounds) >= 36.0);
}

static void KyoTokUpdateWideOpaqueFills(UIView *root, CGSize refSize, NSInteger depth, BOOL clear) {
    if (!root || depth < 0) return;
    UIColor *saved = objc_getAssociatedObject(root, KyoTokSuiteClearedFillKey);
    if (clear) {
        if (KyoTokIsWideOpaqueFill(root, refSize)) {
            if (!saved) {
                objc_setAssociatedObject(root, KyoTokSuiteClearedFillKey,
                                         root.backgroundColor, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            root.backgroundColor = [UIColor clearColor];
        }
    } else if (saved) {
        root.backgroundColor = saved;
        objc_setAssociatedObject(root, KyoTokSuiteClearedFillKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    for (UIView *sub in root.subviews) {
        if (objc_getAssociatedObject(sub, KyoTokSuiteIsGlassTagKey)) continue;
        KyoTokUpdateWideOpaqueFills(sub, refSize, depth - 1, clear);
    }
}

static UIView *KyoTokFindTopSheetView(UIView *root) {
    if (!root) return nil;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    NSUInteger head = 0;
    while (head < queue.count && head < 90) {
        UIView *cur = queue[head++];
        if (KyoTokIsWideOpaqueFill(cur, root.bounds.size)) return cur;
        [queue addObjectsFromArray:cur.subviews];
    }
    return nil;
}

static void KyoTokRetintBubbleLabelsAndIcons(UIView *root, UIColor *fg, NSInteger depth) {
    if (!root || depth > 4) return;
    if ([root isKindOfClass:[UILabel class]]) {
        UILabel *lbl = (UILabel *)root;
        if (!objc_getAssociatedObject(lbl, KyoTokSuiteSavedStyleKey)) {
            objc_setAssociatedObject(lbl, KyoTokSuiteSavedStyleKey,
                                     @{ @"tc": lbl.textColor ?: [NSNull null] },
                                     OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        lbl.textColor = fg;
    } else if ([root isKindOfClass:[UIImageView class]]) {
        UIImageView *iv = (UIImageView *)root;
        if (iv.bounds.size.width <= 26.0 && iv.bounds.size.height <= 26.0 &&
            iv.image && iv.image.renderingMode == UIImageRenderingModeAlwaysTemplate) {
            if (!objc_getAssociatedObject(iv, KyoTokSuiteSavedStyleKey)) {
                objc_setAssociatedObject(iv, KyoTokSuiteSavedStyleKey,
                                         @{ @"tint": iv.tintColor ?: [NSNull null] },
                                         OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            iv.tintColor = fg;
        }
    }
    for (UIView *sub in root.subviews) {
        if (objc_getAssociatedObject(sub, KyoTokSuiteIsGlassTagKey)) continue;
        KyoTokRetintBubbleLabelsAndIcons(sub, fg, depth + 1);
    }
}

static void KyoTokRestoreBubbleLabelsAndIcons(UIView *root, NSInteger depth) {
    if (!root || depth > 4) return;
    NSDictionary *snap = objc_getAssociatedObject(root, KyoTokSuiteSavedStyleKey);
    if (snap) {
        if ([root isKindOfClass:[UILabel class]] && snap[@"tc"]) {
            id tc = snap[@"tc"];
            ((UILabel *)root).textColor = (tc == [NSNull null]) ? nil : tc;
            objc_setAssociatedObject(root, KyoTokSuiteSavedStyleKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        } else if ([root isKindOfClass:[UIImageView class]] && snap[@"tint"]) {
            id t = snap[@"tint"];
            ((UIImageView *)root).tintColor = (t == [NSNull null]) ? nil : t;
            objc_setAssociatedObject(root, KyoTokSuiteSavedStyleKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
    for (UIView *sub in root.subviews) {
        KyoTokRestoreBubbleLabelsAndIcons(sub, depth + 1);
    }
}

void KyoTokApplyGlassToRepostBubble(UIView *bubbleView) {
    if (![bubbleView isKindOfClass:[UIView class]]) return;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_reposts"];
    if (!enabled) {
        KyoTokRestoreViewStyleIfNeeded(bubbleView);
        KyoTokRestoreBubbleLabelsAndIcons(bubbleView, 0);
        return;
    }
    CGFloat h = CGRectGetHeight(bubbleView.bounds);
    CGFloat w = CGRectGetWidth(bubbleView.bounds);
    if (w < 28.0 || h < 20.0) return;

    // Clear solid white/grey backgrounds inside the bubble so the video shows through real glass.
    for (UIView *sub in bubbleView.subviews) {
        if (objc_getAssociatedObject(sub, KyoTokSuiteIsGlassTagKey)) continue;
        if ([sub isKindOfClass:[UILabel class]] || [sub isKindOfClass:[UIImageView class]] ||
            [sub isKindOfClass:[UIControl class]]) {
            continue;
        }
        NSString *sn = NSStringFromClass([sub class]);
        if ([sn containsString:@"Avatar"] || [sn containsString:@"Badge"]) continue;
        UIColor *bg = sub.backgroundColor;
        if (bg && CGColorGetAlpha(bg.CGColor) > 0.45 &&
            CGRectGetWidth(sub.bounds) >= w * 0.55 &&
            CGRectGetHeight(sub.bounds) >= h * 0.55) {
            KyoTokSaveViewStyleIfNeeded(sub);
            sub.backgroundColor = [UIColor clearColor];
            sub.layer.borderWidth = 0.0;
        }
    }

    UIColor *tint = [UIColor colorWithWhite:0.06 alpha:0.26];
    CACornerMask allCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                              kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
    UIVisualEffectView *glass = KyoTokApplyGlassBackdrop(bubbleView, h * 0.5, allCorners, YES, YES, tint, YES);
    if (glass) {
        glass.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
        bubbleView.layer.borderWidth = 0.0;
    }
    KyoTokRetintBubbleLabelsAndIcons(bubbleView, [UIColor colorWithWhite:1.0 alpha:0.95], 0);
}

void KyoTokApplyGlassToSheetVC(UIViewController *vc, NSString *subKey, CGFloat radius) {
    if (!vc || !vc.isViewLoaded) return;
    UIView *root = vc.view;
    BOOL enabled = root.window != nil && [KyoTokSettings isLiquidSuiteEnabledForKey:subKey];
    UIView *existingGlass = objc_getAssociatedObject(root, KyoTokSuiteGlassViewKey);
    if (!enabled) {
        if (existingGlass) {
            UIView *sheet = existingGlass.superview ?: root;
            KyoTokRestoreViewStyleIfNeeded(sheet);
            KyoTokUpdateWideOpaqueFills(sheet, root.bounds.size, 8, NO);
            objc_setAssociatedObject(root, KyoTokSuiteGlassViewKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return;
    }
    UIView *sheet = existingGlass ? existingGlass.superview : KyoTokFindTopSheetView(root);
    if (!sheet) return;
    BOOL light = (root.traitCollection.userInterfaceStyle == UIUserInterfaceStyleLight);
    CACornerMask topCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    UIVisualEffectView *glass = KyoTokApplySmokedSheetBackdrop(sheet, MAX(sheet.layer.cornerRadius, radius),
                                                               topCorners, light, 0.36, YES);
    if (glass) {
        objc_setAssociatedObject(root, KyoTokSuiteGlassViewKey, glass, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    KyoTokUpdateWideOpaqueFills(sheet, root.bounds.size, 8, YES);
}


void KyoTokClearScrollAndCellFills(UIView *root, NSInteger depth, BOOL clear) {
    if (!root || depth < 0) return;
    if (objc_getAssociatedObject(root, KyoTokSuiteIsGlassTagKey)) return;
    NSString *clsName = NSStringFromClass([root class]);
    BOOL isContainer = [root isKindOfClass:[UITableView class]] ||
                       [root isKindOfClass:[UICollectionView class]] ||
                       [root isKindOfClass:[UITableViewCell class]] ||
                       [root isKindOfClass:[UICollectionViewCell class]] ||
                       [root isKindOfClass:[UITableViewHeaderFooterView class]] ||
                       [root isKindOfClass:[UIScrollView class]] ||
                       [clsName containsString:@"ContentView"] ||
                       [clsName containsString:@"Background"] ||
                       [clsName containsString:@"Stack"] ||
                       [clsName containsString:@"Container"] ||
                       [clsName containsString:@"Card"] ||
                       [clsName containsString:@"Section"] ||
                       [clsName containsString:@"Cell"] ||
                       [clsName containsString:@"Menu"] ||
                       [clsName containsString:@"Header"] ||
                       [clsName containsString:@"Group"];
    BOOL skipControl = [root isKindOfClass:[UILabel class]] ||
                       [root isKindOfClass:[UIImageView class]] ||
                       [root isKindOfClass:[UIControl class]] ||
                       [root isKindOfClass:[UIVisualEffectView class]] ||
                       [root isKindOfClass:[UITextView class]];
    if (clear) {
        if (!skipControl && root.backgroundColor) {
            CGFloat alpha = CGColorGetAlpha(root.backgroundColor.CGColor);
            if (isContainer ? (alpha > 0.005) : (alpha >= 0.02 && CGRectGetHeight(root.bounds) >= 20.0)) {
                if (!objc_getAssociatedObject(root, KyoTokSuiteClearedFillKey)) {
                    objc_setAssociatedObject(root, KyoTokSuiteClearedFillKey,
                                             root.backgroundColor, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                }
                root.backgroundColor = [UIColor clearColor];
            }
        }
        // Remove faint/opaque card layer fills and borders inside the drawer so glass flows seamlessly.
        if (!skipControl && root.layer.backgroundColor &&
            CGColorGetAlpha(root.layer.backgroundColor) > 0.005 &&
            CGRectGetHeight(root.bounds) >= 20.0) {
            if (!objc_getAssociatedObject(root, KyoTokSuiteClearedFillKey)) {
                objc_setAssociatedObject(root, KyoTokSuiteClearedFillKey,
                                         [UIColor colorWithCGColor:root.layer.backgroundColor],
                                         OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            root.layer.backgroundColor = [UIColor clearColor].CGColor;
        }
        if (!skipControl && root.layer.borderWidth > 0.0 && CGRectGetHeight(root.bounds) >= 24.0) {
            root.layer.borderWidth = 0.0;
        }
    } else {
        UIColor *saved = objc_getAssociatedObject(root, KyoTokSuiteClearedFillKey);
        if (saved) {
            root.backgroundColor = saved;
            objc_setAssociatedObject(root, KyoTokSuiteClearedFillKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
    for (UIView *sub in root.subviews) {
        if (objc_getAssociatedObject(sub, KyoTokSuiteIsGlassTagKey)) continue;
        KyoTokClearScrollAndCellFills(sub, depth - 1, clear);
    }
}


void KyoTokStyleSettingsViewController(UIViewController *vc) {
    if (!vc || !vc.isViewLoaded) return;
    UIView *root = vc.view;
    BOOL enabled = root.window != nil && [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_settings_pages"];
    BOOL wasStyled = [objc_getAssociatedObject(root, KyoTokSettingsWasStyledKey) boolValue];
    if (!enabled) {
        if (wasStyled) {
            KyoTokRestoreViewStyleIfNeeded(root);
            KyoTokClearScrollAndCellFills(root, 6, NO);
            objc_setAssociatedObject(root, KyoTokSettingsWasStyledKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return;
    }
    BOOL light = (root.traitCollection.userInterfaceStyle == UIUserInterfaceStyleLight);
    KyoTokApplySmokedSheetBackdrop(root, 0.0,
                                   kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                                   kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner,
                                   light, 0.42, YES);
    KyoTokClearScrollAndCellFills(root, 4, YES);
    objc_setAssociatedObject(root, KyoTokSettingsWasStyledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UINavigationBar *navBar = vc.navigationController.navigationBar;
    if (navBar && !objc_getAssociatedObject(navBar, KyoTokSettingsWasStyledKey)) {
        UINavigationBarAppearance *app = [[UINavigationBarAppearance alloc] init];
        [app configureWithTransparentBackground];
        app.backgroundEffect = [UIBlurEffect effectWithStyle:(light ? UIBlurEffectStyleSystemMaterialLight : UIBlurEffectStyleSystemMaterialDark)];
        app.backgroundColor = light ? [UIColor colorWithWhite:1.0 alpha:0.22] : [UIColor colorWithWhite:0.04 alpha:0.26];
        navBar.standardAppearance = app;
        navBar.scrollEdgeAppearance = app;
        objc_setAssociatedObject(navBar, KyoTokSettingsWasStyledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

