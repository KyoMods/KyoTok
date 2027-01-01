%config(generator=internal);
#import "KyoTokHooksPrivate.h"

static const void *KyoTokOrigStreakViewInfoKey = &KyoTokOrigStreakViewInfoKey;
static const void *KyoTokHadOrigStreakInfoKey = &KyoTokHadOrigStreakInfoKey;
static const void *KyoTokStreakAppliedVisualKey = &KyoTokStreakAppliedVisualKey;
static const void *KyoTokStreakAppliedSigKey = &KyoTokStreakAppliedSigKey;
static const void *KyoTokStreakWasHiddenKey = &KyoTokStreakWasHiddenKey;
static const void *KyoTokHostWasHiddenKey = &KyoTokHostWasHiddenKey;

static __thread NSInteger KyoTokStreakApplyDepth = 0;
static __thread BOOL KyoTokStreakDidUpdateInfoInOrig = NO;

@interface KyoTokAWEStreakViewConfiguration : NSObject
- (BOOL)forceDarkColours;
- (BOOL)shouldAnimateForLittleFire;
- (void)setShouldAnimateForLittleFire:(BOOL)animate;
- (BOOL)shouldAniamteForRestoreFire;
- (void)setShouldAniamteForRestoreFire:(BOOL)animate;
- (void)updateWithViewInfo:(id)viewInfo;
@end

@interface AWEStreakView : UIView
- (void)updateWithViewInfo:(id)viewInfo;
- (void)updateStreakModel:(id)model;
- (void)updateHidden;
- (void)reloadLayout;
- (void)p_cleanAnimation;
- (BOOL)p_shouldHidden;
- (BOOL)p_onFire;
- (UIImageView *)fireImageView;
- (UIView *)fireAnimationView;
- (UILabel *)daysLabel;
- (UIImage *)activeIconImage;
- (UIColor *)fireColor;
- (id)viewInfo;
- (KyoTokAWEStreakViewConfiguration *)configuration;
@end

@interface AWEIMMessageTitleView : UIView
- (void)configWithViewModel:(id)viewModel;
- (void)p_configStreakView;
- (UIView *)streakView;
@end

@interface KyoTokAWEStreakViewInfo : NSObject
@property (nonatomic, assign) NSInteger status;
@property (nonatomic, assign) NSInteger days;
@property (nonatomic, assign) NSInteger streakLevel;
@property (nonatomic, copy) NSString *conversationID;
@property (nonatomic, assign) NSInteger conversationType;
@property (nonatomic, assign) NSInteger cmdType;
@property (nonatomic, copy) NSString *messageScene;
- (instancetype)initWithStreakModel:(id)model;
- (BOOL)isActive;
- (BOOL)isValid;
- (BOOL)isGrey;
@end

@interface KyoTokAWEStreakView : UIView
- (void)updateWithViewInfo:(id)viewInfo;
- (void)updateStreakModel:(id)model;
- (void)updateHidden;
- (void)reloadLayout;
- (void)p_cleanAnimation;
- (BOOL)p_shouldHidden;
- (BOOL)p_onFire;
- (UIImageView *)fireImageView;
- (UIView *)fireAnimationView;
- (UILabel *)daysLabel;
- (UIImage *)activeIconImage;
- (UIColor *)fireColor;
- (id)viewInfo;
- (KyoTokAWEStreakViewConfiguration *)configuration;
@end

@interface KyoTokAWEManagedStreakView : UIView
- (void)updateStreakModel:(id)model;
- (void)unbind;
@end

@interface KyoTokChatListStreakView : UIView
@end

@interface KyoTokAWEStreakTrackerElement : NSObject
+ (BOOL)isGreyStatus:(NSInteger)status;
@end

@interface KyoTokAWEIMMessageTitleView : UIView
- (void)configWithViewModel:(id)viewModel;
- (void)p_configStreakView;
- (UIView *)streakView;
@end

static NSHashTable<KyoTokAWEStreakView *> *KyoTokTrackedStreakViews(void) {
    static NSHashTable<KyoTokAWEStreakView *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

static NSHashTable<KyoTokAWEIMMessageTitleView *> *KyoTokTrackedTitleViews(void) {
    static NSHashTable<KyoTokAWEIMMessageTitleView *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

static NSHashTable<KyoTokAWEManagedStreakView *> *KyoTokTrackedManagedStreakViews(void) {
    static NSHashTable<KyoTokAWEManagedStreakView *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

static NSHashTable<KyoTokChatListStreakView *> *KyoTokTrackedChatListStreakViews(void) {
    static NSHashTable<KyoTokChatListStreakView *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

static id KyoTokStreakReadIvar(id obj, const char *name) {
    if (!obj || !name) return nil;
    Class cls = object_getClass(obj);
    Ivar iv = NULL;
    while (cls && !iv) {
        iv = class_getInstanceVariable(cls, name);
        cls = class_getSuperclass(cls);
    }
    if (!iv) return nil;
    const char *enc = ivar_getTypeEncoding(iv);
    // Swift ObjC-bridged classes (AWEManagedStreakView, ChatListStreakView) emit empty "" ivar encodings.
    if (enc && enc[0] != '@' && enc[0] != '\0') return nil;
    return object_getIvar(obj, iv);
}

static KyoTokAWEStreakView *KyoTokFindInnerStreakView(UIView *host) {
    if (!host) return nil;
    Class streakViewCls = objc_getClass("AWEStreakView");
    if (!streakViewCls) return nil;
    UIView *cur = host;
    for (int depth = 0; cur && depth < 4; depth++) {
        if ([cur isKindOfClass:streakViewCls]) {
            return (KyoTokAWEStreakView *)cur;
        }
        id inner = KyoTokStreakReadIvar(cur, "innerView");
        if (!inner) inner = KyoTokStreakReadIvar(cur, "_innerView");
        if (!inner) inner = KyoTokStreakReadIvar(cur, "streakView");
        if (!inner) inner = KyoTokStreakReadIvar(cur, "_streakView");
        if ([inner isKindOfClass:[UIView class]] && inner != cur && inner != host) {
            cur = (UIView *)inner;
            continue;
        }
        UIView *found = nil;
        for (UIView *sub in cur.subviews) {
            if ([sub isKindOfClass:streakViewCls]) {
                found = sub;
                break;
            }
        }
        if (found) return (KyoTokAWEStreakView *)found;
        break;
    }
    return nil;
}

static NSInteger KyoTokResolvedOngoingStreakStatus(void) {
    static NSInteger cachedStatus = -1;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class statusUtils = objc_getClass("_TtC17TikTokIMImplSwift17StreakStatusUtils");
        Class trackerElem = objc_getClass("AWEStreakTrackerElement");
        if (statusUtils && [statusUtils respondsToSelector:@selector(isOngoing:)]) {
            for (NSInteger s = 0; s <= 10; s++) {
                BOOL ongoing = NO;
                BOOL ended = NO;
                BOOL grey = NO;
                @try {
                    ongoing = [(id)statusUtils isOngoing:s];
                    if ([statusUtils respondsToSelector:@selector(isEnded:)]) {
                        ended = [(id)statusUtils isEnded:s];
                    }
                    if (trackerElem && [trackerElem respondsToSelector:@selector(isGreyStatus:)]) {
                        grey = [(id)trackerElem isGreyStatus:s];
                    }
                } @catch (__unused NSException *ex) {
                    continue;
                }
                if (ongoing && !ended && !grey) {
                    cachedStatus = s;
                    os_log(OS_LOG_DEFAULT, "KyoTok visual streaks resolved ongoing status = %ld", (long)s);
                    break;
                }
            }
        }
        if (cachedStatus < 0) cachedStatus = 1;
    });
    return cachedStatus;
}

// In TikTok 48.3.0 (AWEStreakResourceLoadManager), streakLevel is the milestone day threshold itself:
// [3, 10, 30, 100, 200] (NOT 1..5). Passing 1..5 misses levels 4/5 and maps 30->3 (Level 1 orange).
static NSArray<NSNumber *> *KyoTokStreakMilestoneThresholds(void) {
    NSMutableArray<NSNumber *> *parsed = [NSMutableArray array];
    @try {
        Class resMgrCls = objc_getClass("AWEStreakResourceLoadManager");
        if (resMgrCls && [resMgrCls respondsToSelector:@selector(sharedInstance)]) {
            id mgr = [resMgrCls performSelector:@selector(sharedInstance)];
            SEL mapSel = NSSelectorFromString(@"resourceMappingModel");
            id mapModel = (mgr && [mgr respondsToSelector:mapSel]) ? [mgr valueForKey:@"resourceMappingModel"] : nil;
            SEL levelsSel = NSSelectorFromString(@"levels");
            id levels = (mapModel && [mapModel respondsToSelector:levelsSel]) ? [mapModel valueForKey:@"levels"] : nil;
            if ([levels isKindOfClass:[NSArray class]]) {
                for (id item in (NSArray *)levels) {
                    if ([item isKindOfClass:[NSNumber class]]) {
                        NSInteger v = [(NSNumber *)item integerValue];
                        if (v > 0) [parsed addObject:@(v)];
                    } else if ([item respondsToSelector:NSSelectorFromString(@"level")]) {
                        id lv = [item valueForKey:@"level"];
                        if ([lv isKindOfClass:[NSNumber class]] && [(NSNumber *)lv integerValue] > 0) {
                            [parsed addObject:lv];
                        }
                    }
                }
            }
        }
    } @catch (__unused NSException *ex) {}

    if (parsed.count >= 3) {
        NSArray<NSNumber *> *sorted = [[NSSet setWithArray:parsed].allObjects sortedArrayUsingSelector:@selector(compare:)];
        if (sorted.count >= 3) return sorted;
    }
    return @[ @3, @10, @30, @100, @200 ];
}

static NSInteger KyoTokStreakLevelForDays(NSInteger days) {
    NSArray<NSNumber *> *thresholds = KyoTokStreakMilestoneThresholds();
    NSInteger chosen = thresholds.firstObject.integerValue;
    for (NSNumber *th in thresholds) {
        if (days >= th.integerValue) {
            chosen = th.integerValue;
        } else {
            break;
        }
    }
    return chosen;
}

// Matches AWEStreakResourceLoadManager +p_defaultMilestoneFontColorHexForLevel:resourceName:isDark: in TikTok 48.3.0.
static UIColor *KyoTokStreakColorForLevel(NSInteger level, BOOL isDark) {
    if (level >= 200) {
        return isDark
            ? [UIColor colorWithRed:0.729 green:0.486 blue:1.000 alpha:1.0] // #BA7CFF
            : [UIColor colorWithRed:0.651 green:0.337 blue:1.000 alpha:1.0]; // #A656FF
    }
    if (level >= 100) {
        return isDark
            ? [UIColor colorWithRed:1.000 green:0.345 blue:0.976 alpha:1.0] // #FF58F9
            : [UIColor colorWithRed:0.992 green:0.129 blue:0.965 alpha:1.0]; // #FD21F6
    }
    if (level >= 30) {
        return isDark
            ? [UIColor colorWithRed:1.000 green:0.353 blue:0.467 alpha:1.0] // #FF5A77
            : [UIColor colorWithRed:1.000 green:0.188 blue:0.329 alpha:1.0]; // #FF3054
    }
    if (level >= 10) {
        return isDark
            ? [UIColor colorWithRed:1.000 green:0.447 blue:0.275 alpha:1.0] // #FF7246
            : [UIColor colorWithRed:1.000 green:0.282 blue:0.059 alpha:1.0]; // #FF480F
    }
    return isDark
        ? [UIColor colorWithRed:1.000 green:0.533 blue:0.275 alpha:1.0] // #FF8846
        : [UIColor colorWithRed:1.000 green:0.400 blue:0.075 alpha:1.0]; // #FF6613
}

static BOOL KyoTokStreakViewUsesDarkPalette(KyoTokAWEStreakView *view) {
    @try {
        KyoTokAWEStreakViewConfiguration *cfg =
            [view respondsToSelector:@selector(configuration)] ? [view configuration] : nil;
        if (cfg && [cfg respondsToSelector:@selector(forceDarkColours)] && [cfg forceDarkColours]) {
            return YES;
        }
    } @catch (__unused NSException *ex) {}
    return view.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
}

static BOOL KyoTokIsInFeedAuthorView(UIView *view) {
    UIView *cur = view.superview;
    for (int up = 0; cur && up < 8; up++, cur = cur.superview) {
        NSString *cls = NSStringFromClass([cur class]);
        if ([cls containsString:@"AuthorUserNameButton"] || [cls containsString:@"PlayInteraction"]) {
            return YES;
        }
    }
    return NO;
}

static void KyoTokSaveOrigViewInfo(KyoTokAWEStreakView *view, id origInfo) {
    objc_setAssociatedObject(view, KyoTokHadOrigStreakInfoKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(view, KyoTokOrigStreakViewInfoKey, origInfo, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static BOOL KyoTokOrigInfoIsActiveOrGrey(KyoTokAWEStreakViewInfo *origInfo) {
    if (!origInfo) return NO;
    NSInteger days = [origInfo respondsToSelector:@selector(days)] ? [origInfo days] : 0;
    if (days <= 0) return NO;
    if ([origInfo respondsToSelector:@selector(isValid)]) {
        return [origInfo isValid];
    }
    NSInteger status = [origInfo respondsToSelector:@selector(status)] ? [origInfo status] : 0;
    return (status == 1 || status == 2 || status == 3);
}

static BOOL KyoTokShouldApplyVisualToView(KyoTokAWEStreakView *view, KyoTokAWEStreakViewInfo *origInfo) {
    if (![KyoTokSettings boolForKey:@"visual_streaks"]) return NO;
    if (KyoTokOrigInfoIsActiveOrGrey(origInfo)) return YES;
    NSString *mode = [KyoTokSettings visualStreakMode];
    if (![mode isEqualToString:@"all"]) return NO;
    // Do not inject synthetic flames onto unrelated video feed authors.
    return !KyoTokIsInFeedAuthorView(view);
}

static NSString *KyoTokCurrentVisualSignature(void) {
    return [NSString stringWithFormat:@"%ld|%@",
            (long)[KyoTokSettings visualStreakDays],
            [KyoTokSettings visualStreakMode] ?: @""];
}

static id KyoTokBuildVisualViewInfo(id origInfo) {
    Class infoCls = objc_getClass("AWEStreakViewInfo");
    // AWEStreakViewInfo is a Swift class whose -[init] unconditionally traps via fatalError.
    if (!infoCls || ![infoCls instancesRespondToSelector:@selector(initWithStreakModel:)]) return nil;
    NSInteger days = [KyoTokSettings visualStreakDays];
    NSInteger level = KyoTokStreakLevelForDays(days);
    NSInteger status = KyoTokResolvedOngoingStreakStatus();

    KyoTokAWEStreakViewInfo *fake = nil;
    @try {
        fake = [(KyoTokAWEStreakViewInfo *)[infoCls alloc] initWithStreakModel:nil];
    } @catch (__unused NSException *ex) {
        return nil;
    }
    if (!fake) return nil;

    if ([fake respondsToSelector:@selector(setDays:)]) [fake setDays:days];
    if ([fake respondsToSelector:@selector(setStatus:)]) [fake setStatus:status];
    if ([fake respondsToSelector:@selector(setStreakLevel:)]) [fake setStreakLevel:level];

    if (origInfo) {
        if ([origInfo respondsToSelector:@selector(conversationID)] &&
            [fake respondsToSelector:@selector(setConversationID:)]) {
            id cid = [(KyoTokAWEStreakViewInfo *)origInfo conversationID];
            if ([cid isKindOfClass:[NSString class]] && [(NSString *)cid length] > 0) {
                [fake setConversationID:(NSString *)cid];
            }
        }
        if ([origInfo respondsToSelector:@selector(conversationType)] &&
            [fake respondsToSelector:@selector(setConversationType:)]) {
            [fake setConversationType:[(KyoTokAWEStreakViewInfo *)origInfo conversationType]];
        }
        if ([origInfo respondsToSelector:@selector(cmdType)] &&
            [fake respondsToSelector:@selector(setCmdType:)]) {
            [fake setCmdType:[(KyoTokAWEStreakViewInfo *)origInfo cmdType]];
        }
        if ([origInfo respondsToSelector:@selector(messageScene)] &&
            [fake respondsToSelector:@selector(setMessageScene:)]) {
            id scene = [(KyoTokAWEStreakViewInfo *)origInfo messageScene];
            if ([scene isKindOfClass:[NSString class]] && [(NSString *)scene length] > 0) {
                [fake setMessageScene:(NSString *)scene];
            }
        }
    }
    return fake;
}

static void KyoTokSuppressStreakTransitionAnimations(KyoTokAWEStreakView *view) {
    @try {
        KyoTokAWEStreakViewConfiguration *cfg =
            [view respondsToSelector:@selector(configuration)] ? [view configuration] : nil;
        if (cfg) {
            if ([cfg respondsToSelector:@selector(setShouldAnimateForLittleFire:)]) {
                [cfg setShouldAnimateForLittleFire:NO];
            }
            if ([cfg respondsToSelector:@selector(setShouldAniamteForRestoreFire:)]) {
                [cfg setShouldAniamteForRestoreFire:NO];
            }
        }
        if ([view respondsToSelector:@selector(fireAnimationView)] && [view fireAnimationView]) {
            if ([view respondsToSelector:@selector(p_cleanAnimation)]) {
                [view p_cleanAnimation];
            }
        }
    } @catch (__unused NSException *ex) {}
}

static void KyoTokEnsureVisualFlameAppearance(KyoTokAWEStreakView *view) {
    if (!view) return;
    NSInteger days = [KyoTokSettings visualStreakDays];
    NSInteger level = KyoTokStreakLevelForDays(days);
    BOOL isDark = KyoTokStreakViewUsesDarkPalette(view);
    UIColor *fallbackColor = KyoTokStreakColorForLevel(level, isDark);

    // Clear any Lottie flame animation (which hides fireImageView with an old-tier animation).
    KyoTokSuppressStreakTransitionAnimations(view);

    @try {
        UILabel *daysLbl = [view respondsToSelector:@selector(daysLabel)] ? [view daysLabel] : nil;
        if ([daysLbl isKindOfClass:[UILabel class]]) {
            NSString *text = [NSString stringWithFormat:@"%ld", (long)days];
            if (![daysLbl.text isEqualToString:text]) {
                daysLbl.text = text;
            }
            daysLbl.hidden = NO;
            daysLbl.alpha = 1.0;
            UIColor *fireCol = [view respondsToSelector:@selector(fireColor)] ? [view fireColor] : nil;
            daysLbl.textColor = fireCol ?: fallbackColor;
        }
        UIImageView *fireIV = [view respondsToSelector:@selector(fireImageView)] ? [view fireImageView] : nil;
        if ([fireIV isKindOfClass:[UIImageView class]]) {
            fireIV.hidden = NO;
            fireIV.alpha = 1.0;
            // Always update image from activeIconImage so old/reused tier icons are replaced immediately.
            UIImage *nativeImg = [view respondsToSelector:@selector(activeIconImage)] ? [view activeIconImage] : nil;
            if (nativeImg) {
                fireIV.tintColor = nil;
                fireIV.image = nativeImg;
            } else {
                UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:14.0 weight:UIImageSymbolWeightSemibold];
                UIImage *sf = [[UIImage systemImageNamed:@"flame.fill" withConfiguration:cfg]
                               imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
                fireIV.tintColor = fallbackColor;
                fireIV.image = sf;
            }
        }
    } @catch (__unused NSException *ex) {}

    if (view.hidden) {
        objc_setAssociatedObject(view, KyoTokStreakWasHiddenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        view.hidden = NO;
    }
    if (view.alpha < 0.05) view.alpha = 1.0;
}

static void KyoTokApplyVisualToStreakView(KyoTokAWEStreakView *view, BOOL force) {
    if (!view || KyoTokStreakApplyDepth > 0) return;
    KyoTokWeakAdd(KyoTokTrackedStreakViews(), view);

    if (![objc_getAssociatedObject(view, KyoTokHadOrigStreakInfoKey) boolValue]) {
        id currentInfo = [view respondsToSelector:@selector(viewInfo)] ? [view viewInfo] : nil;
        KyoTokSaveOrigViewInfo(view, currentInfo);
    }
    id origInfo = objc_getAssociatedObject(view, KyoTokOrigStreakViewInfoKey);
    BOOL shouldApply = KyoTokShouldApplyVisualToView(view, (KyoTokAWEStreakViewInfo *)origInfo);
    BOOL wasApplied = [objc_getAssociatedObject(view, KyoTokStreakAppliedVisualKey) boolValue];
    NSString *sig = shouldApply ? KyoTokCurrentVisualSignature() : nil;
    if (!force) {
        if (shouldApply && wasApplied &&
            [objc_getAssociatedObject(view, KyoTokStreakAppliedSigKey) isEqualToString:sig]) {
            return;
        }
        if (!shouldApply && !wasApplied) {
            return;
        }
    }

    KyoTokStreakApplyDepth++;
    @try {
        if (shouldApply) {
            id fakeInfo = KyoTokBuildVisualViewInfo(origInfo);
            if (fakeInfo && [view respondsToSelector:@selector(updateWithViewInfo:)]) {
                [view updateWithViewInfo:fakeInfo];
            }
            KyoTokEnsureVisualFlameAppearance(view);
            objc_setAssociatedObject(view, KyoTokStreakAppliedVisualKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(view, KyoTokStreakAppliedSigKey, sig, OBJC_ASSOCIATION_COPY_NONATOMIC);
            if ([view respondsToSelector:@selector(reloadLayout)]) [view reloadLayout];
            KyoTokEnsureVisualFlameAppearance(view);
            [view invalidateIntrinsicContentSize];
            [view.superview setNeedsLayout];
        } else if (wasApplied) {
            objc_setAssociatedObject(view, KyoTokStreakAppliedVisualKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(view, KyoTokStreakAppliedSigKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
            KyoTokSuppressStreakTransitionAnimations(view);
            if ([view respondsToSelector:@selector(updateWithViewInfo:)]) {
                [view updateWithViewInfo:origInfo];
            }
            if ([objc_getAssociatedObject(view, KyoTokStreakWasHiddenKey) boolValue]) {
                objc_setAssociatedObject(view, KyoTokStreakWasHiddenKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                view.hidden = YES;
            }
            if ([view respondsToSelector:@selector(updateHidden)]) [view updateHidden];
            if ([view respondsToSelector:@selector(reloadLayout)]) [view reloadLayout];
            [view invalidateIntrinsicContentSize];
            [view.superview setNeedsLayout];
        }
    } @catch (__unused NSException *ex) {
    } @finally {
        KyoTokStreakApplyDepth--;
    }
}

static void KyoTokApplyVisualToStreakHost(UIView *host, BOOL force) {
    if (!host || KyoTokStreakApplyDepth > 0) return;
    KyoTokAWEStreakView *inner = KyoTokFindInnerStreakView(host);
    if (!inner) return;
    KyoTokApplyVisualToStreakView(inner, force);
    if (inner == host) return;

    id origInfo = objc_getAssociatedObject(inner, KyoTokOrigStreakViewInfoKey);
    BOOL shouldApply = KyoTokShouldApplyVisualToView(inner, (KyoTokAWEStreakViewInfo *)origInfo);
    if (shouldApply) {
        BOOL changed = NO;
        if (host.hidden) {
            objc_setAssociatedObject(host, KyoTokHostWasHiddenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            host.hidden = NO;
            changed = YES;
        }
        if (host.alpha < 0.05) {
            host.alpha = 1.0;
            changed = YES;
        }
        if (changed) {
            [host invalidateIntrinsicContentSize];
            [host.superview setNeedsLayout];
        }
    } else if ([objc_getAssociatedObject(host, KyoTokHostWasHiddenKey) boolValue]) {
        objc_setAssociatedObject(host, KyoTokHostWasHiddenKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        host.hidden = YES;
        [host invalidateIntrinsicContentSize];
        [host.superview setNeedsLayout];
    }
}

void KyoTokApplyLiveVisualStreaks(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        for (KyoTokAWEStreakView *sv in KyoTokWeakAll(KyoTokTrackedStreakViews())) {
            KyoTokApplyVisualToStreakView(sv, NO);
        }
        for (KyoTokAWEManagedStreakView *mv in KyoTokWeakAll(KyoTokTrackedManagedStreakViews())) {
            KyoTokApplyVisualToStreakHost(mv, NO);
        }
        for (KyoTokChatListStreakView *cv in KyoTokWeakAll(KyoTokTrackedChatListStreakViews())) {
            KyoTokApplyVisualToStreakHost(cv, NO);
        }
        for (KyoTokAWEIMMessageTitleView *tv in KyoTokWeakAll(KyoTokTrackedTitleViews())) {
            UIView *sv = [tv respondsToSelector:@selector(streakView)] ? [tv streakView] : nil;
            if (sv) KyoTokApplyVisualToStreakHost(sv, NO);
        }
    });
}

%group StreakVisualHooks

%hook AWEStreakView

- (void)layoutSubviews {
    %orig;
    if (KyoTokStreakApplyDepth > 0) return;
    KyoTokWeakAdd(KyoTokTrackedStreakViews(), (KyoTokAWEStreakView *)self);
    if ([KyoTokSettings boolForKey:@"visual_streaks"]) {
        KyoTokApplyVisualToStreakView((KyoTokAWEStreakView *)self, NO);
    }
}

- (void)updateWithViewInfo:(id)viewInfo {
    if (KyoTokStreakApplyDepth > 0) {
        %orig(viewInfo);
        return;
    }
    KyoTokStreakDidUpdateInfoInOrig = YES;
    KyoTokWeakAdd(KyoTokTrackedStreakViews(), (KyoTokAWEStreakView *)self);
    KyoTokSaveOrigViewInfo((KyoTokAWEStreakView *)self, viewInfo);
    if (!KyoTokShouldApplyVisualToView((KyoTokAWEStreakView *)self, (KyoTokAWEStreakViewInfo *)viewInfo)) {
        objc_setAssociatedObject(self, KyoTokStreakAppliedVisualKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(self, KyoTokStreakAppliedSigKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
        objc_setAssociatedObject(self, KyoTokStreakWasHiddenKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        %orig(viewInfo);
        return;
    }
    id fakeInfo = KyoTokBuildVisualViewInfo(viewInfo);
    NSString *sig = KyoTokCurrentVisualSignature();
    KyoTokStreakApplyDepth++;
    @try {
        %orig(fakeInfo ?: viewInfo);
        KyoTokEnsureVisualFlameAppearance((KyoTokAWEStreakView *)self);
        objc_setAssociatedObject(self, KyoTokStreakAppliedVisualKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(self, KyoTokStreakAppliedSigKey, sig, OBJC_ASSOCIATION_COPY_NONATOMIC);
    } @finally {
        KyoTokStreakApplyDepth--;
    }
}

- (void)updateStreakModel:(id)model {
    if (KyoTokStreakApplyDepth > 0) {
        %orig(model);
        return;
    }
    KyoTokWeakAdd(KyoTokTrackedStreakViews(), (KyoTokAWEStreakView *)self);
    BOOL prevDidUpdate = KyoTokStreakDidUpdateInfoInOrig;
    KyoTokStreakDidUpdateInfoInOrig = NO;
    %orig(model);
    BOOL handledViaViewInfo = KyoTokStreakDidUpdateInfoInOrig;
    KyoTokStreakDidUpdateInfoInOrig = prevDidUpdate;

    // -[AWEStreakView updateStreakModel:] delegates to -[AWEStreakView updateWithViewInfo:], which
    // already captured the real origInfo and applied fakeInfo. Only fall back if it did not run
    // so we NEVER overwrite origInfo with our own fakeInfo.
    if (!handledViaViewInfo) {
        @try {
            id realInfo = [self respondsToSelector:@selector(viewInfo)] ? [self viewInfo] : nil;
            KyoTokSaveOrigViewInfo((KyoTokAWEStreakView *)self, realInfo);
            KyoTokApplyVisualToStreakView((KyoTokAWEStreakView *)self, YES);
        } @catch (__unused NSException *ex) {}
    }
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    %orig(previousTraitCollection);
    if (KyoTokStreakApplyDepth > 0) return;
    if ([KyoTokSettings boolForKey:@"visual_streaks"] &&
        [objc_getAssociatedObject(self, KyoTokStreakAppliedVisualKey) boolValue]) {
        KyoTokStreakApplyDepth++;
        @try {
            KyoTokEnsureVisualFlameAppearance((KyoTokAWEStreakView *)self);
        } @finally {
            KyoTokStreakApplyDepth--;
        }
    }
}

- (BOOL)p_shouldHidden {
    if ([KyoTokSettings boolForKey:@"visual_streaks"]) {
        id origInfo = objc_getAssociatedObject(self, KyoTokOrigStreakViewInfoKey);
        if (KyoTokShouldApplyVisualToView((KyoTokAWEStreakView *)self, (KyoTokAWEStreakViewInfo *)origInfo)) {
            return NO;
        }
    }
    return %orig;
}

- (BOOL)p_onFire {
    if ([KyoTokSettings boolForKey:@"visual_streaks"]) {
        id origInfo = objc_getAssociatedObject(self, KyoTokOrigStreakViewInfoKey);
        if (KyoTokShouldApplyVisualToView((KyoTokAWEStreakView *)self, (KyoTokAWEStreakViewInfo *)origInfo)) {
            return YES;
        }
    }
    return %orig;
}

%end

%hook AWEManagedStreakView

- (void)updateStreakModel:(id)model {
    %orig(model);
    if (KyoTokStreakApplyDepth > 0) return;
    KyoTokWeakAdd(KyoTokTrackedManagedStreakViews(), (KyoTokAWEManagedStreakView *)self);
    if ([KyoTokSettings boolForKey:@"visual_streaks"]) {
        KyoTokApplyVisualToStreakHost((UIView *)self, NO);
    }
}

- (void)unbind {
    %orig;
    if (KyoTokStreakApplyDepth > 0) return;
    KyoTokAWEStreakView *inner = KyoTokFindInnerStreakView((UIView *)self);
    if (inner) {
        objc_setAssociatedObject(inner, KyoTokHadOrigStreakInfoKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(inner, KyoTokOrigStreakViewInfoKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(inner, KyoTokStreakAppliedVisualKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(inner, KyoTokStreakAppliedSigKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
        objc_setAssociatedObject(inner, KyoTokStreakWasHiddenKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    objc_setAssociatedObject(self, KyoTokHostWasHiddenKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (void)layoutSubviews {
    %orig;
    if (KyoTokStreakApplyDepth > 0) return;
    KyoTokWeakAdd(KyoTokTrackedManagedStreakViews(), (KyoTokAWEManagedStreakView *)self);
    if ([KyoTokSettings boolForKey:@"visual_streaks"]) {
        KyoTokApplyVisualToStreakHost((UIView *)self, NO);
    }
}

%end

%hook AWEIMMessageTitleView

- (void)p_configStreakView {
    %orig;
    if (KyoTokStreakApplyDepth > 0) return;
    KyoTokWeakAdd(KyoTokTrackedTitleViews(), (KyoTokAWEIMMessageTitleView *)self);
    if ([KyoTokSettings boolForKey:@"visual_streaks"]) {
        UIView *sv = [self respondsToSelector:@selector(streakView)] ? [self streakView] : nil;
        if (sv) KyoTokApplyVisualToStreakHost(sv, NO);
    }
}

- (void)configWithViewModel:(id)viewModel {
    %orig(viewModel);
    if (KyoTokStreakApplyDepth > 0) return;
    KyoTokWeakAdd(KyoTokTrackedTitleViews(), (KyoTokAWEIMMessageTitleView *)self);
    if ([KyoTokSettings boolForKey:@"visual_streaks"]) {
        UIView *sv = [self respondsToSelector:@selector(streakView)] ? [self streakView] : nil;
        if (sv) KyoTokApplyVisualToStreakHost(sv, NO);
    }
}

%end

%end

%group ChatListStreakVisualHooks

%hook KyoTokChatListStreakView

- (void)layoutSubviews {
    %orig;
    if (KyoTokStreakApplyDepth > 0) return;
    KyoTokWeakAdd(KyoTokTrackedChatListStreakViews(), (KyoTokChatListStreakView *)self);
    if ([KyoTokSettings boolForKey:@"visual_streaks"]) {
        KyoTokApplyVisualToStreakHost((UIView *)self, NO);
    }
}

%end

%end

void KyoTokInitStreakVisualHooks(void) {
    if (objc_getClass("AWEStreakView")) {
        %init(StreakVisualHooks);
    }
    Class chatListStreakCls = objc_getClass("_TtC17TikTokIMImplSwift18ChatListStreakView");
    if (chatListStreakCls) {
        %init(ChatListStreakVisualHooks, KyoTokChatListStreakView = chatListStreakCls);
    }
}
