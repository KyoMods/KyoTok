%config(generator=internal);
#import "KyoTokLiquidSuitePrivate.h"

%group AlwaysOnColorFlashHooks

%hook ACCRecordTorchServiceImplNew

- (BOOL)p_isFillLightPanelEnabled {
    return YES;
}

- (BOOL)p_useNewSelfieFillLight {
    return YES;
}

%end

%end

%group RepostTextHooks
%hook TTKCIShareABRepostText
+ (BOOL)addTextEnabled {
    if ([KyoTokSettings boolForKey:@"repost_add_text"]) return YES;
    return %orig;
}
%end
%end

%group RepostSelfABHooks
%hook TTKCIShareABExposeRepostButton
+ (BOOL)enableSelfRepost {
    if ([KyoTokSettings boolForKey:@"own_repost"] || [KyoTokSettings boolForKey:@"auto_repost_own"]) return YES;
    return %orig;
}
%end
%end

%group RepostLongPressHooks
%hook TTKRepostlongPressLikeToRepostConfig
+ (BOOL)enable {
    if ([KyoTokSettings boolForKey:@"repost_long_press_like"]) return YES;
    return %orig;
}
+ (BOOL)isOnLowDeviceEnabled {
    if ([KyoTokSettings boolForKey:@"repost_long_press_like"]) return YES;
    return %orig;
}
%end
%end

%group RepostCommentABHooks
%hook TTKABTest
+ (long long)enableCommentRepost {
    if ([KyoTokSettings boolForKey:@"comment_repost"]) return 1;
    return %orig;
}
+ (BOOL)commentRepostEnabledAnyMode {
    if ([KyoTokSettings boolForKey:@"comment_repost"]) return YES;
    return %orig;
}
+ (BOOL)fwtfRepostInteractionEnabled {
    if ([KyoTokSettings boolForKey:@"repost_interact"]) return YES;
    return %orig;
}
+ (BOOL)friendsV3EnableRepostCommentInput {
    if ([KyoTokSettings boolForKey:@"repost_interact"]) return YES;
    return %orig;
}
+ (BOOL)friendsTabRepostMixInteractionEnable {
    if ([KyoTokSettings boolForKey:@"repost_interact"]) return YES;
    return %orig;
}
%end
%end

%group RepostPublicInteractABHooks
%hook KyoTokRepostPublicInteractExp
+ (BOOL)enableQuickEmojiBar {
    if ([KyoTokSettings boolForKey:@"repost_interact"]) return YES;
    return %orig;
}
+ (BOOL)enableReplyMention {
    if ([KyoTokSettings boolForKey:@"repost_interact"]) return YES;
    return %orig;
}
+ (BOOL)enableZeroReplyGuide {
    if ([KyoTokSettings boolForKey:@"repost_interact"]) return YES;
    return %orig;
}
+ (BOOL)enablePanelSwipeDismiss {
    if ([KyoTokSettings boolForKey:@"repost_interact"]) return YES;
    return %orig;
}
+ (BOOL)enableNoticeQuickAction {
    if ([KyoTokSettings boolForKey:@"repost_interact"]) return YES;
    return %orig;
}
%end
%end

static NSString *KyoTokCurrentUserUID(void) {
    for (NSString *clsName in @[ @"AWEUserManager", @"AWELoginService" ]) {
        Class cls = objc_getClass(clsName.UTF8String);
        if (!cls) continue;
        id mgr = nil;
        if ([cls respondsToSelector:@selector(sharedInstance)]) mgr = [cls sharedInstance];
        else if ([cls respondsToSelector:@selector(sharedManager)]) mgr = [cls sharedManager];
        if (!mgr) continue;
        id user = nil;
        if ([mgr respondsToSelector:@selector(currentLoginUser)]) user = [mgr currentLoginUser];
        else if ([mgr respondsToSelector:@selector(currentUser)]) user = [mgr currentUser];
        id uid = KyoTokSafeValue(user, @"userID") ?: KyoTokSafeValue(user, @"uid");
        if ([uid isKindOfClass:[NSString class]] && [(NSString *)uid length] > 0) return uid;
    }
    return nil;
}

%group RepostOwnCheckHooks
%hook TTKUpvoteConfigImpl
- (BOOL)canCreateRepostWithAvailabilityCheckerModel:(id)model {
    BOOL origAllowed = %orig(model);
    BOOL selfRepostEnabled = [KyoTokSettings boolForKey:@"own_repost"] || [KyoTokSettings boolForKey:@"auto_repost_own"];
    if (origAllowed || !selfRepostEnabled) return origAllowed;
    id aweme = KyoTokSafeValue(model, @"awemeModel");
    id author = KyoTokSafeValue(aweme, @"author");
    id authorUID = KyoTokSafeValue(author, @"userID") ?: KyoTokSafeValue(author, @"uid");
    NSString *meUID = KyoTokCurrentUserUID();
    if ([authorUID isKindOfClass:[NSString class]] && meUID.length &&
        [(NSString *)authorUID isEqualToString:meUID]) {
        return YES;
    }
    return origAllowed;
}
%end
%end

%group CleanPlayerVisualSearchHooks
%hook TTKVisualSearchFullSizeElement
- (BOOL)needShow {
    if ([KyoTokSettings boolForKey:@"exp_hide_visual_search"]) return NO;
    return %orig;
}
- (void)checkIfNeedShow {
    if ([KyoTokSettings boolForKey:@"exp_hide_visual_search"]) return;
    %orig;
}
- (void)checkIfNeedShow:(BOOL)arg {
    if ([KyoTokSettings boolForKey:@"exp_hide_visual_search"]) return;
    %orig(arg);
}
- (void)showTags:(BOOL)arg {
    if ([KyoTokSettings boolForKey:@"exp_hide_visual_search"]) return;
    %orig(arg);
}
- (void)fetchTags {
    if ([KyoTokSettings boolForKey:@"exp_hide_visual_search"]) return;
    %orig;
}
- (void)preFetchTagsIfNeeded {
    if ([KyoTokSettings boolForKey:@"exp_hide_visual_search"]) return;
    %orig;
}
%end

%hook TTKVisualSearchTipsContainerView
- (void)didMoveToWindow {
    %orig;
    if ([KyoTokSettings boolForKey:@"exp_hide_visual_search"]) self.hidden = YES;
}
- (void)setHidden:(BOOL)hidden {
    %orig([KyoTokSettings boolForKey:@"exp_hide_visual_search"] ? YES : hidden);
}
%end

%hook TTKVisualSearchPhotoSearchTipsView
- (void)didMoveToWindow {
    %orig;
    if ([KyoTokSettings boolForKey:@"exp_hide_visual_search"]) self.hidden = YES;
}
- (void)setHidden:(BOOL)hidden {
    %orig([KyoTokSettings boolForKey:@"exp_hide_visual_search"] ? YES : hidden);
}
%end
%end

#pragma mark - Experimental Whole-App Liquid Glass Suite Hooks

%group RepostGlassWhoHooks
%hook TTKUpvoteBubbleElementWhiteWhoRepostedView
- (void)layoutSubviews {
    %orig;
    KyoTokApplyGlassToRepostBubble(self);
}
%end
%end

%group RepostGlassGuideHooks
%hook TTKUpvoteBubbleElementWhiteGuideView
- (void)layoutSubviews {
    %orig;
    KyoTokApplyGlassToRepostBubble(self);
}
%end
%end

%group RepostGlassNewStyleHooks
%hook RepostNewStyleBubbleContentView
- (void)layoutSubviews {
    %orig;
    UIView *pill = [self respondsToSelector:@selector(repostPillButtonView)] ? [self repostPillButtonView] : nil;
    UIView *guide = [self respondsToSelector:@selector(noteGuideBubbleView)] ? [self noteGuideBubbleView] : nil;
    BOOL appliedChild = NO;
    if ([pill isKindOfClass:[UIView class]] &&
        CGRectGetWidth(pill.bounds) >= 28.0 && CGRectGetHeight(pill.bounds) >= 20.0) {
        KyoTokApplyGlassToRepostBubble(pill);
        appliedChild = YES;
    }
    if ([guide isKindOfClass:[UIView class]] && guide != pill &&
        CGRectGetWidth(guide.bounds) >= 28.0 && CGRectGetHeight(guide.bounds) >= 20.0) {
        KyoTokApplyGlassToRepostBubble(guide);
        appliedChild = YES;
    }
    if (!appliedChild) {
        KyoTokApplyGlassToRepostBubble((UIView *)self);
    }
}
%end
%end

%group RepostGlassNoteGuideHooks
%hook RepostNoteGuideBubbleView
- (void)layoutSubviews {
    %orig;
    KyoTokApplyGlassToRepostBubble(self);
}
%end
%end

%group SuiteCommentsHooks
%hook TTKCommentPanelViewController
- (void)viewDidLayoutSubviews {
    %orig;
    KyoTokApplyGlassToSheetVC(self, @"lg_comments", 26.0);
}
- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    KyoTokApplyGlassToSheetVC(self, @"lg_comments", 26.0);
}
%end
%end

%group SuiteCommentInputHooks
%hook KyoTokCommentTextBgView
- (void)layoutSubviews {
    %orig;
    UIView *view = (UIView *)self;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_comments"];
    if (!enabled) {
        KyoTokRestoreViewStyleIfNeeded(view);
        return;
    }
    CGFloat h = CGRectGetHeight(view.bounds);
    CACornerMask allCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                              kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
    UIColor *tint = [UIColor colorWithWhite:1.0 alpha:0.08];
    KyoTokApplyGlassBackdrop(view, MIN(22.0, h * 0.5), allCorners, YES, YES, tint, YES);
}
%end
%end

%group SuiteShareHooks
%hook AWESharePanelViewController
- (void)viewDidLayoutSubviews {
    %orig;
    KyoTokApplyGlassToSheetVC(self, @"lg_share_sheet", 26.0);
}
%end
%end

%group SuiteActionSheetHooks
%hook TUXActionSheetViewController
- (void)viewDidLayoutSubviews {
    %orig;
    KyoTokApplyGlassToSheetVC(self, @"lg_share_sheet", 26.0);
    if (!self.isViewLoaded) return;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_share_sheet"];
    for (UIView *sub in self.view.subviews) {
        if (CGRectGetHeight(sub.bounds) >= 40.0 && CGRectGetHeight(sub.bounds) <= 58.0 &&
            CGRectGetWidth(sub.bounds) >= CGRectGetWidth(self.view.bounds) * 0.65 &&
            CGRectGetMaxY(sub.frame) >= CGRectGetHeight(self.view.bounds) - 110.0) {
            if (!enabled) {
                KyoTokRestoreViewStyleIfNeeded(sub);
            } else {
                CACornerMask allCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                                          kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
                KyoTokApplyGlassBackdrop(sub, CGRectGetHeight(sub.bounds) * 0.5, allCorners,
                                         NO, YES, [UIColor colorWithWhite:0.08 alpha:0.24], YES);
            }
        }
    }
}
%end
%end

%group SuiteChatChromeHooks
%hook AWEIMMessageListViewController
- (void)viewDidLayoutSubviews {
    %orig;
    if (!self.isViewLoaded) return;
    UIView *root = self.view;
    BOOL enabled = root.window != nil && [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_chat_chrome"];
    CGFloat w = CGRectGetWidth(root.bounds);
    for (UIView *sub in root.subviews) {
        if (objc_getAssociatedObject(sub, KyoTokSuiteIsGlassTagKey)) continue;
        BOOL isHeader = (CGRectGetMinY(sub.frame) <= 10.0 &&
                         CGRectGetHeight(sub.bounds) >= 44.0 &&
                         CGRectGetHeight(sub.bounds) <= 130.0 &&
                         CGRectGetWidth(sub.bounds) >= w * 0.85);
        if (!isHeader) continue;
        if (!enabled) {
            KyoTokRestoreViewStyleIfNeeded(sub);
            continue;
        }
        // Keep chat header clean and seamless (no harsh rectangular smoked slab above messages).
        KyoTokSaveViewStyleIfNeeded(sub);
        sub.backgroundColor = [UIColor clearColor];
    }
}
%end
%end

static BOOL KyoTokViewHasVisibleFill(UIView *v) {
    if (!v) return NO;
    CGFloat a = 0.0;
    if (v.backgroundColor && [v.backgroundColor getRed:NULL green:NULL blue:NULL alpha:&a] && a > 0.03) {
        return YES;
    }
    if (v.backgroundColor && [v.backgroundColor getWhite:NULL alpha:&a] && a > 0.03) {
        return YES;
    }
    if (v.layer.backgroundColor && CGColorGetAlpha(v.layer.backgroundColor) > 0.03) {
        return YES;
    }
    return NO;
}

static void KyoTokStyleChatInputContainer(UIView *container) {
    if (![container isKindOfClass:[UIView class]]) return;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_chat_chrome"];

    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:container];
    NSUInteger head = 0;
    UITextView *textView = nil;
    while (head < queue.count && head < 140) {
        UIView *cur = queue[head++];
        if (objc_getAssociatedObject(cur, KyoTokSuiteIsGlassTagKey)) continue;
        if (!enabled) {
            KyoTokRestoreViewStyleIfNeeded(cur);
        }
        if (!textView && [cur isKindOfClass:[UITextView class]] && CGRectGetHeight(cur.bounds) >= 20.0) {
            textView = (UITextView *)cur;
        }
        [queue addObjectsFromArray:cur.subviews];
    }
    if (!enabled) return;

    CGFloat rootW = CGRectGetWidth(container.bounds);
    CGFloat rootH = CGRectGetHeight(container.bounds);
    if (rootW < 120.0 || rootH < 28.0) return;

    // Locate the exact rounded input capsule view inside ChatInputPlainContainerView.
    // Prefer a view that:
    //  1) Already carries our glass tag, OR
    //  2) Has a visible rounded pill background (cornerRadius >= 12, height 32..64, width >= 140).
    UIView *pillHost = nil;
    CGFloat bestScore = -1.0;
    for (UIView *cur in queue) {
        if (objc_getAssociatedObject(cur, KyoTokSuiteIsGlassTagKey)) continue;
        if ([cur isKindOfClass:[UITextView class]] ||
            [cur isKindOfClass:[UILabel class]] ||
            [cur isKindOfClass:[UIImageView class]] ||
            [cur isKindOfClass:[UIControl class]] ||
            [cur isKindOfClass:[UIStackView class]]) continue;
        CGFloat cw = CGRectGetWidth(cur.bounds);
        CGFloat ch = CGRectGetHeight(cur.bounds);
        if (cw < 140.0 || ch < 32.0 || ch > 68.0) continue;

        NSString *cn = NSStringFromClass([cur class]);
        BOOL isPlainContainer = [cn containsString:@"ChatInputPlainContainerView"];
        BOOL isScrim = [cn containsString:@"WallpaperScrimView"];
        BOOL hasGlass = (objc_getAssociatedObject(cur, KyoTokSuiteGlassViewKey) != nil);
        BOOL hasFill = KyoTokViewHasVisibleFill(cur);
        BOOL hasRadius = (cur.layer.cornerRadius >= 12.0);
        BOOL containsText = (textView && [textView isDescendantOfView:cur]);

        CGFloat score = 0.0;
        if (isPlainContainer) score += 40.0;
        if (hasRadius) score += 35.0;
        if (hasFill || hasGlass) score += 30.0;
        if (containsText) score += 25.0;
        if (isScrim) score += 20.0;
        // Prefer the widest real pill (wrapping text + trailing icons), but not a full-screen wrapper.
        score += MIN(cw, 400.0) * 0.05;

        if ((hasRadius || isPlainContainer || hasFill || hasGlass) && score > bestScore) {
            bestScore = score;
            pillHost = cur;
        }
    }

    if (!pillHost && textView) {
        UIView *walk = textView.superview;
        for (NSInteger depth = 0; depth < 6 && walk; depth++) {
            CGFloat ww = CGRectGetWidth(walk.bounds);
            CGFloat wh = CGRectGetHeight(walk.bounds);
            if (ww >= 140.0 && wh >= 32.0 && wh <= 68.0) {
                pillHost = walk;
            }
            if (walk == container) break;
            walk = walk.superview;
        }
    }

    if (!pillHost) return;

    // Remove any stale glass attached to any view other than pillHost inside this input container.
    for (UIView *cur in queue) {
        if (cur == pillHost || objc_getAssociatedObject(cur, KyoTokSuiteIsGlassTagKey)) continue;
        if (objc_getAssociatedObject(cur, KyoTokSuiteGlassViewKey)) {
            KyoTokRestoreViewStyleIfNeeded(cur);
        }
    }

    // Clear opaque gray backgrounds inside pillHost (textView, intermediate wrappers, and scrim layers).
    if (textView) {
        KyoTokRestoreViewStyleIfNeeded(textView);
        textView.backgroundColor = [UIColor clearColor];
        textView.layer.borderWidth = 0.0;
        if ([textView isDescendantOfView:pillHost]) {
            UIView *inner = textView.superview;
            while (inner && inner != pillHost) {
                KyoTokRestoreViewStyleIfNeeded(inner);
                inner.backgroundColor = [UIColor clearColor];
                inner.layer.borderWidth = 0.0;
                inner = inner.superview;
            }
        }
    }
    CGFloat pillW = CGRectGetWidth(pillHost.bounds);
    for (UIView *cur in queue) {
        if (cur == pillHost || cur == textView ||
            objc_getAssociatedObject(cur, KyoTokSuiteIsGlassTagKey)) continue;
        if (![cur isDescendantOfView:pillHost]) continue;
        if ([cur isKindOfClass:[UIControl class]] ||
            [cur isKindOfClass:[UILabel class]] ||
            [cur isKindOfClass:[UIImageView class]]) continue;
        CGFloat cw = CGRectGetWidth(cur.bounds);
        CGFloat ch = CGRectGetHeight(cur.bounds);
        NSString *cn = NSStringFromClass([cur class]);
        BOOL isScrim = [cn containsString:@"WallpaperScrimView"] || [cn containsString:@"Background"];
        if (isScrim || (cw >= pillW * 0.45 && ch >= 26.0 && KyoTokViewHasVisibleFill(cur))) {
            KyoTokSaveViewStyleIfNeeded(cur);
            cur.backgroundColor = [UIColor clearColor];
            cur.layer.backgroundColor = [UIColor clearColor].CGColor;
            cur.layer.borderWidth = 0.0;
            if ([cur isKindOfClass:[UIVisualEffectView class]]) {
                cur.hidden = YES;
            }
        }
    }

    // Match SuiteCommentInputHooks sleek proportions (~42 pt pill height when single-line,
    // expanding gracefully on multiline input, with clean horizontal breathing room).
    CGFloat ph = CGRectGetHeight(pillHost.bounds);
    CGFloat sleekH = ph;
    CGFloat sleekY = 0.0;
    if (textView && [textView isDescendantOfView:pillHost]) {
        CGRect tvRect = [textView convertRect:textView.bounds toView:pillHost];
        CGFloat tvH = CGRectGetHeight(tvRect);
        CGFloat midY = CGRectGetMidY(tvRect);
        if (tvH <= 40.0 && ph > 44.0) {
            sleekH = 42.0;
            sleekY = round(midY - sleekH * 0.5);
        } else if (tvH > 40.0 && ph > tvH + 10.0) {
            sleekH = MIN(ph, tvH + 8.0);
            sleekY = round(midY - sleekH * 0.5);
        }
        sleekY = MAX(0.0, MIN(sleekY, MAX(0.0, ph - sleekH)));
    } else if (ph > 46.0) {
        sleekH = 42.0;
        sleekY = round((ph - sleekH) * 0.5);
    }

    CGFloat screenW = UIScreen.mainScreen.bounds.size.width;
    CGFloat hInset = (pillW >= screenW - 14.0) ? 8.0 : ((pillW >= screenW - 22.0) ? 4.0 : 0.0);
    CGFloat sleekW = MAX(120.0, pillW - hInset * 2.0);
    CGFloat radius = MIN(21.0, sleekH * 0.5);

    CACornerMask allCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                              kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
    pillHost.layer.borderWidth = 0.0;
    UIVisualEffectView *glass = KyoTokApplyGlassBackdrop(pillHost, radius, allCorners,
                                                         YES, YES, [UIColor colorWithWhite:1.0 alpha:0.08], YES);
    if (glass) {
        KyoTokUpdateGlassBackdropFrame(glass, CGRectMake(hInset, sleekY, sleekW, sleekH), radius, allCorners);
    }
}

static void KyoTokStyleChatInputTree(UIView *root) {
    if (![root isKindOfClass:[UIView class]]) return;
    Class plainCls = objc_getClass("_TtC17TikTokIMImplSwift27ChatInputPlainContainerView");
    if (plainCls) {
        NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:root];
        NSUInteger h = 0;
        BOOL foundPlain = NO;
        while (h < q.count && h < 120) {
            UIView *v = q[h++];
            if (objc_getAssociatedObject(v, KyoTokSuiteIsGlassTagKey)) continue;
            if ([v isKindOfClass:plainCls]) {
                KyoTokStyleChatInputContainer(v);
                foundPlain = YES;
                continue;
            }
            [q addObjectsFromArray:v.subviews];
        }
        if (foundPlain) return;
    }
    KyoTokStyleChatInputContainer(root);
}

%group SuiteChatInputHooks
%hook ChatInputViewController
- (void)viewDidLayoutSubviews {
    %orig;
    UIViewController *vc = (UIViewController *)self;
    if (!vc.isViewLoaded) return;
    KyoTokStyleChatInputTree(vc.view);
}
- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    UIViewController *vc = (UIViewController *)self;
    if (!vc.isViewLoaded) return;
    KyoTokStyleChatInputTree(vc.view);
    __weak UIView *weakView = vc.view;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (weakView) KyoTokStyleChatInputTree(weakView);
    });
}
%end
%end

%group SuiteChatPlainContainerHooks
%hook ChatInputPlainContainerView
- (void)layoutSubviews {
    %orig;
    KyoTokStyleChatInputContainer((UIView *)self);
}
- (void)didMoveToWindow {
    %orig;
    UIView *v = (UIView *)self;
    if (!v.window) return;
    KyoTokStyleChatInputContainer(v);
    __weak UIView *weakV = v;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (weakV) KyoTokStyleChatInputContainer(weakV);
    });
}
- (void)setBackgroundColor:(UIColor *)color {
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_chat_chrome"] &&
        objc_getAssociatedObject(self, KyoTokSuiteGlassViewKey)) {
        %orig([UIColor clearColor]);
        return;
    }
    %orig(color);
}
%end
%end

%group SuiteChatStageHooks
%hook ChatInputStageView
- (void)layoutSubviews {
    %orig;
    KyoTokStyleChatInputTree((UIView *)self);
}
%end
%end

%group SuiteCommentFakeInputHooks
%hook TTKCommentPanelFakeInputBarView
- (void)layoutSubviews {
    %orig;
    UIView *view = (UIView *)self;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_comments"];
    if (!enabled) {
        KyoTokRestoreViewStyleIfNeeded(view);
        return;
    }
    BOOL light = (view.traitCollection.userInterfaceStyle == UIUserInterfaceStyleLight);
    KyoTokApplySmokedSheetBackdrop(view, 0.0,
                                   kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner,
                                   light, 0.24, YES);
    UIView *textBg = KyoTokReadObjectIvar(view, "_textBgView");
    if ([textBg isKindOfClass:[UIView class]]) {
        CGFloat th = CGRectGetHeight(textBg.bounds);
        CACornerMask allCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                                  kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
        KyoTokApplyGlassBackdrop(textBg, MIN(22.0, th * 0.5), allCorners,
                                 NO, YES, [UIColor colorWithWhite:1.0 alpha:0.09], YES);
    }
}
%end
%end

%group SuiteCommentHeaderHooks
%hook AWECommentListHeaderView
- (void)layoutSubviews {
    %orig;
    UIView *view = (UIView *)self;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_comments"];
    if (!enabled) {
        KyoTokRestoreViewStyleIfNeeded(view);
        return;
    }
    KyoTokSaveViewStyleIfNeeded(view);
    view.backgroundColor = [UIColor clearColor];
}
%end
%end


%group SuiteTUXMenuHooks
%hook TUXMenu
- (void)viewDidLayoutSubviews {
    %orig;
    UIViewController *vc = (UIViewController *)self;
    if (!vc.isViewLoaded || !vc.view.window) return;
    BOOL drawerOn = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"];
    BOOL panelsOn = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_panels"];
    if (!drawerOn && !panelsOn) {
        KyoTokRestoreViewStyleIfNeeded(vc.view);
        KyoTokClearScrollAndCellFills(vc.view, 6, NO);
        return;
    }
    UIView *drawer = drawerOn ? KyoTokFindSideDrawerPanel(vc.view, vc.view.window.bounds.size) : nil;
    if (drawer) {
        KyoTokApplyChatGPTSideDrawer(drawer, vc);
        return;
    }
    BOOL light = (vc.view.traitCollection.userInterfaceStyle == UIUserInterfaceStyleLight);
    CACornerMask allCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                              kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
    KyoTokApplySmokedSheetBackdrop(vc.view, 22.0, allCorners, light, 0.36, YES);
    KyoTokClearScrollAndCellFills(vc.view, 6, YES);
}
%end
%end

%group SuiteFeedTopHooks
%hook TTKFeedTopTabView
- (void)layoutSubviews {
    %orig;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_top"];
    if (!enabled) {
        KyoTokRestoreViewStyleIfNeeded(self);
        return;
    }
    CGFloat h = CGRectGetHeight(self.bounds);
    if (h >= 24.0 && h <= 64.0) {
        CACornerMask allCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                                  kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
        UIColor *tint = [UIColor colorWithWhite:0.05 alpha:0.20];
        KyoTokApplyGlassBackdrop(self, h * 0.5, allCorners, NO, YES, tint, YES);
    }
}
%end
%end

%group SuiteFeedTabControlHooks
%hook TikTokFeedTabControl
- (void)layoutSubviews {
    %orig;
    UIView *view = (UIView *)self;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_top"];
    if (!enabled) {
        KyoTokRestoreViewStyleIfNeeded(view);
        return;
    }
    CGFloat h = CGRectGetHeight(view.bounds);
    if (h >= 24.0 && h <= 56.0 && CGRectGetWidth(view.bounds) >= 88.0) {
        CACornerMask allCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                                  kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
        KyoTokApplyGlassBackdrop(view, h * 0.5, allCorners, NO, YES,
                                 [UIColor colorWithWhite:0.05 alpha:0.22], YES);
    }
}
%end
%end

%group SuiteFeedCornerHooks
%hook TTKFeedTabCornerItemView
- (void)layoutSubviews {
    %orig;
    UIView *view = (UIView *)self;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_top"];
    if (!enabled) {
        KyoTokRestoreViewStyleIfNeeded(view);
        return;
    }
    CGFloat h = CGRectGetHeight(view.bounds);
    CGFloat w = CGRectGetWidth(view.bounds);
    if (w >= 26.0 && w <= 72.0 && h >= 26.0 && h <= 52.0) {
        CACornerMask allCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                                  kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
        KyoTokApplyGlassBackdrop(view, MIN(w, h) * 0.5, allCorners, NO, YES,
                                 [UIColor colorWithWhite:0.06 alpha:0.24], YES);
    }
}
%end
%end

%group SuiteFeedTakoHooks
%hook TTKFeedTakoEntranceButton
- (void)layoutSubviews {
    %orig;
    UIView *view = (UIView *)self;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_top"];
    if (!enabled) {
        KyoTokRestoreViewStyleIfNeeded(view);
        return;
    }
    CGFloat h = CGRectGetHeight(view.bounds);
    if (h >= 24.0 && h <= 56.0) {
        CACornerMask allCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                                  kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
        KyoTokApplyGlassBackdrop(view, h * 0.5, allCorners, NO, YES,
                                 [UIColor colorWithWhite:0.06 alpha:0.24], YES);
    }
}
%end
%end

%group SuiteSearchBarHooks
%hook AWESearchBar
- (void)layoutSubviews {
    %orig;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_search_bar"];
    UITextField *field = nil;
    if ([self respondsToSelector:@selector(searchTextField)]) {
        field = self.searchTextField;
    }
    if (!field) return;
    if (!enabled) {
        KyoTokRestoreViewStyleIfNeeded(field);
        return;
    }
    CGFloat h = CGRectGetHeight(field.bounds);
    CACornerMask allCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                              kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
    UIColor *tint = [UIColor colorWithWhite:0.10 alpha:0.18];
    KyoTokApplyGlassBackdrop(field, MIN(18.0, h * 0.5), allCorners, NO, YES, tint, YES);
}
%end
%end

%group SuiteInboxHooks
%hook TTKInboxListViewController
- (void)viewDidLayoutSubviews {
    %orig;
    if (!self.isViewLoaded) return;
    UIView *root = self.view;
    BOOL enabled = root.window != nil && [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_inbox_chrome"];
    CGFloat w = CGRectGetWidth(root.bounds);
    for (UIView *sub in root.subviews) {
        if (objc_getAssociatedObject(sub, KyoTokSuiteIsGlassTagKey)) continue;
        if (CGRectGetMinY(sub.frame) <= 10.0 &&
            CGRectGetHeight(sub.bounds) >= 44.0 &&
            CGRectGetHeight(sub.bounds) <= 130.0 &&
            CGRectGetWidth(sub.bounds) >= w * 0.85) {
            if (!enabled) {
                KyoTokRestoreViewStyleIfNeeded(sub);
            } else {
                // Remove any opaque/smoked rectangular slab across the top of Inbox so stories flow cleanly.
                KyoTokRestoreViewStyleIfNeeded(sub);
                KyoTokSaveViewStyleIfNeeded(sub);
                sub.backgroundColor = [UIColor clearColor];
                sub.layer.backgroundColor = [UIColor clearColor].CGColor;
            }
        }
    }
}
%end
%end

%group SuiteInboxNavWidgetHooks
%hook TTKInboxNavBarWidget
- (void)layoutSubviews {
    %orig;
    UIView *view = (UIView *)self;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_inbox_chrome"];
    if (!enabled) {
        KyoTokRestoreViewStyleIfNeeded(view);
        for (UIView *sub in view.subviews) {
            KyoTokRestoreViewStyleIfNeeded(sub);
        }
        return;
    }
    KyoTokSaveViewStyleIfNeeded(view);
    view.backgroundColor = [UIColor clearColor];
    view.layer.backgroundColor = [UIColor clearColor].CGColor;
    for (UIView *sub in view.subviews) {
        if ([sub isKindOfClass:[UIControl class]] || [NSStringFromClass([sub class]) containsString:@"Button"]) {
            CGFloat w = CGRectGetWidth(sub.bounds);
            CGFloat h = CGRectGetHeight(sub.bounds);
            if (w >= 26.0 && h >= 26.0 && h <= 46.0) {
                CACornerMask allCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                                          kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
                KyoTokApplyGlassBackdrop(sub, MIN(w, h) * 0.5, allCorners, NO, YES,
                                         [UIColor colorWithWhite:1.0 alpha:0.07], YES);
            }
        }
    }
}
%end
%end

%group SuiteInboxWidgetHooks
%hook TTKInboxWidgetViewController
- (void)viewDidLayoutSubviews {
    %orig;
    UIViewController *vc = (UIViewController *)self;
    if (!vc.isViewLoaded || !vc.view.window) return;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_inbox_chrome"];
    CGFloat w = CGRectGetWidth(vc.view.bounds);
    for (UIView *sub in vc.view.subviews) {
        if (objc_getAssociatedObject(sub, KyoTokSuiteIsGlassTagKey)) continue;
        if (CGRectGetMinY(sub.frame) <= 8.0 &&
            CGRectGetWidth(sub.bounds) >= w * 0.85 &&
            CGRectGetHeight(sub.bounds) >= 44.0 &&
            CGRectGetHeight(sub.bounds) <= 130.0) {
            if (!enabled) {
                KyoTokRestoreViewStyleIfNeeded(sub);
            } else {
                KyoTokRestoreViewStyleIfNeeded(sub);
                KyoTokSaveViewStyleIfNeeded(sub);
                sub.backgroundColor = [UIColor clearColor];
                sub.layer.backgroundColor = [UIColor clearColor].CGColor;
            }
        }
    }
}
%end
%end

%group SuiteInboxFilterTabHooks
%hook DMInboxFilterTabCell
- (void)layoutSubviews {
    %orig;
    UICollectionViewCell *cell = (UICollectionViewCell *)self;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_inbox_chrome"];
    if (!enabled) {
        KyoTokRestoreViewStyleIfNeeded(cell.contentView);
        KyoTokClearScrollAndCellFills(cell.contentView, 3, NO);
        return;
    }
    CGFloat h = CGRectGetHeight(cell.contentView.bounds);
    if (h >= 22.0 && h <= 46.0) {
        // Clear TikTok's opaque matte gray/blue inner pill fills so real Liquid Glass shows cleanly.
        for (UIView *sub in cell.contentView.subviews) {
            if (objc_getAssociatedObject(sub, KyoTokSuiteIsGlassTagKey)) continue;
            if ([sub isKindOfClass:[UILabel class]] || [sub isKindOfClass:[UIImageView class]]) continue;
            KyoTokSaveViewStyleIfNeeded(sub);
            sub.backgroundColor = [UIColor clearColor];
            sub.layer.backgroundColor = [UIColor clearColor].CGColor;
            sub.layer.borderWidth = 0.0;
        }
        CACornerMask allCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                                  kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
        UIColor *tint = cell.isSelected
            ? [KyoTokSuiteActiveAccentColor() colorWithAlphaComponent:0.22]
            : [UIColor colorWithWhite:1.0 alpha:0.08];
        KyoTokApplyGlassBackdrop(cell.contentView, h * 0.5, allCorners, NO, YES, tint, YES);
    }
}
%end
%end

%group SuiteProfileHeaderHooks
%hook TTKProfileHeaderActionBarView
- (void)layoutSubviews {
    %orig;
    UIView *view = (UIView *)self;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_profile_header"];
    for (UIView *sub in view.subviews) {
        BOOL isButtonLike = [sub isKindOfClass:[UIControl class]] ||
                            [NSStringFromClass([sub class]) containsString:@"Button"];
        if (!isButtonLike) continue;
        if (!enabled) {
            KyoTokRestoreViewStyleIfNeeded(sub);
            continue;
        }
        CGFloat h = CGRectGetHeight(sub.bounds);
        if (h >= 24.0 && h <= 50.0) {
            CACornerMask allCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                                      kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
            KyoTokApplyGlassBackdrop(sub, h * 0.5, allCorners, NO, YES,
                                     [UIColor colorWithWhite:1.0 alpha:0.07], YES);
        }
    }
}
%end
%end

%group SuiteProfileHeaderViewHooks
%hook TTKProfileHeaderView
- (void)layoutSubviews {
    %orig;
    UIView *view = (UIView *)self;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_profile_header"];
    for (UIView *sub in view.subviews) {
        NSString *cn = NSStringFromClass([sub class]);
        BOOL isButtonLike = [sub isKindOfClass:[UIControl class]] || [cn containsString:@"Button"];
        if (!isButtonLike) continue;
        if (!enabled) {
            KyoTokRestoreViewStyleIfNeeded(sub);
            continue;
        }
        CGFloat w = CGRectGetWidth(sub.bounds);
        CGFloat h = CGRectGetHeight(sub.bounds);
        if (w >= 26.0 && h >= 26.0 && h <= 50.0) {
            CACornerMask allCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                                      kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
            KyoTokApplyGlassBackdrop(sub, MIN(w, h) * 0.5, allCorners, NO, YES,
                                     [UIColor colorWithWhite:1.0 alpha:0.07], YES);
        }
    }
}
%end
%end

%group SuiteProfileTabBarHooks
%hook TTKProfileTabBarView
- (void)layoutSubviews {
    %orig;
    UIView *view = (UIView *)self;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_profile_header"];
    if (!enabled) {
        KyoTokRestoreViewStyleIfNeeded(view);
        return;
    }
    CGFloat h = CGRectGetHeight(view.bounds);
    if (h >= 32.0 && h <= 64.0) {
        CACornerMask allCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                                  kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
        KyoTokApplyGlassBackdrop(view, MIN(22.0, h * 0.5), allCorners, NO, YES,
                                 [UIColor colorWithWhite:1.0 alpha:0.05], YES);
    }
}
%end
%end


#pragma mark - Initialization

void KyoTokInitLiquidSuite(void) {
    KyoTokInitProfileBannerHooks();
    if (objc_getClass("ACCRecordTorchServiceImplNew")) {
        %init(AlwaysOnColorFlashHooks);
    }
    if (objc_getClass("TTKCIShareABRepostText")) {
        %init(RepostTextHooks);
    }
    if (objc_getClass("TTKCIShareABExposeRepostButton")) {
        %init(RepostSelfABHooks);
    }
    if (objc_getClass("TTKRepostlongPressLikeToRepostConfig")) {
        %init(RepostLongPressHooks);
    }
    if (objc_getClass("TTKABTest")) {
        %init(RepostCommentABHooks);
    }
    Class repostPubExpCls = objc_getClass("_TtC19TikTokCIShareABTest23RepostPublicInteractExp");
    if (repostPubExpCls) {
        %init(RepostPublicInteractABHooks, KyoTokRepostPublicInteractExp = repostPubExpCls);
    }
    if (objc_getClass("TTKUpvoteConfigImpl")) {
        %init(RepostOwnCheckHooks);
    }
    if (objc_getClass("TTKVisualSearchFullSizeElement") ||
        objc_getClass("TTKVisualSearchTipsContainerView")) {
        %init(CleanPlayerVisualSearchHooks);
    }

    // Repost bubble glass hooks.
    if (objc_getClass("TTKUpvoteBubbleElementWhiteWhoRepostedView")) {
        %init(RepostGlassWhoHooks);
    }
    if (objc_getClass("TTKUpvoteBubbleElementWhiteGuideView")) {
        %init(RepostGlassGuideHooks);
    }
    Class newRepostCls = objc_getClass("TikTokRepostImpl.RepostNewStyleBubbleContentView");
    if (newRepostCls) {
        %init(RepostGlassNewStyleHooks, RepostNewStyleBubbleContentView = newRepostCls);
    }
    Class noteGuideCls = objc_getClass("TikTokRepostImpl.RepostNoteGuideBubbleView");
    if (noteGuideCls) {
        %init(RepostGlassNoteGuideHooks, RepostNoteGuideBubbleView = noteGuideCls);
    }

    // Whole-app Liquid Glass suite hooks.
    if (objc_getClass("TTKCommentPanelViewController")) {
        %init(SuiteCommentsHooks);
    }
    if (objc_getClass("TTKCommentPanelFakeInputBarView")) {
        %init(SuiteCommentFakeInputHooks);
    }
    if (objc_getClass("AWECommentListHeaderView")) {
        %init(SuiteCommentHeaderHooks);
    }
    Class textBgCls = objc_getClass("_TtC17TikTokCommentImpl10TextBgView");
    if (textBgCls) {
        %init(SuiteCommentInputHooks, KyoTokCommentTextBgView = textBgCls);
    }
    if (objc_getClass("AWESharePanelViewController")) {
        %init(SuiteShareHooks);
    }
    if (objc_getClass("TUXActionSheetViewController")) {
        %init(SuiteActionSheetHooks);
    }
    if (objc_getClass("AWEIMMessageListViewController")) {
        %init(SuiteChatChromeHooks);
    }
    Class chatInputCls = objc_getClass("_TtC17TikTokIMImplSwift23ChatInputViewController");
    if (chatInputCls) {
        %init(SuiteChatInputHooks, ChatInputViewController = chatInputCls);
    }
    Class chatPlainCls = objc_getClass("_TtC17TikTokIMImplSwift27ChatInputPlainContainerView");
    if (chatPlainCls) {
        %init(SuiteChatPlainContainerHooks, ChatInputPlainContainerView = chatPlainCls);
    }
    Class chatStageCls = objc_getClass("_TtC17TikTokIMImplSwift18ChatInputStageView");
    if (chatStageCls) {
        %init(SuiteChatStageHooks, ChatInputStageView = chatStageCls);
    }
    KyoTokInitSideDrawerHooks();
    Class tuxMenuCls = objc_getClass("_TtC8TUXSwift7TUXMenu");
    if (tuxMenuCls) {
        %init(SuiteTUXMenuHooks, TUXMenu = tuxMenuCls);
    }
    if (objc_getClass("TTKFeedTopTabView")) {
        %init(SuiteFeedTopHooks);
    }
    if (objc_getClass("TikTokFeedTabControl")) {
        %init(SuiteFeedTabControlHooks);
    }
    if (objc_getClass("TTKFeedTabCornerItemView")) {
        %init(SuiteFeedCornerHooks);
    }
    if (objc_getClass("TTKFeedTakoEntranceButton")) {
        %init(SuiteFeedTakoHooks);
    }
    if (objc_getClass("AWESearchBar")) {
        %init(SuiteSearchBarHooks);
    }
    if (objc_getClass("TTKInboxListViewController")) {
        %init(SuiteInboxHooks);
    }
    if (objc_getClass("TTKInboxNavBarWidget")) {
        %init(SuiteInboxNavWidgetHooks);
    }
    if (objc_getClass("TTKInboxWidgetViewController")) {
        %init(SuiteInboxWidgetHooks);
    }
    if (objc_getClass("DMInboxFilterTabCell")) {
        %init(SuiteInboxFilterTabHooks);
    }
    Class profileHeaderBarCls = objc_getClass("TTKProfileHeaderActionBarView")
        ?: objc_getClass("_TtC21TikTokUserProfileImpl29TTKProfileHeaderActionBarView");
    if (profileHeaderBarCls) {
        %init(SuiteProfileHeaderHooks, TTKProfileHeaderActionBarView = profileHeaderBarCls);
    }
    if (objc_getClass("TTKProfileHeaderView")) {
        %init(SuiteProfileHeaderViewHooks);
    }
    if (objc_getClass("TTKProfileTabBarView")) {
        %init(SuiteProfileTabBarHooks);
    }

    os_log(OS_LOG_DEFAULT, "KyoTok liquid suite initialized");
}
