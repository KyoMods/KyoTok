%config(generator=internal);
#import "KyoTokHooksPrivate.h"

static const void *KyoTokOrigStreakViewInfoKey = &KyoTokOrigStreakViewInfoKey;
static const void *KyoTokHadOrigStreakInfoKey = &KyoTokHadOrigStreakInfoKey;
static const void *KyoTokStreakAppliedVisualKey = &KyoTokStreakAppliedVisualKey;
static const void *KyoTokStreakAppliedSigKey = &KyoTokStreakAppliedSigKey;
static const void *KyoTokStreakWasHiddenKey = &KyoTokStreakWasHiddenKey;

static __thread NSInteger KyoTokStreakApplyDepth = 0;

@interface AWEStreakView : UIView
- (void)updateWithViewInfo:(id)viewInfo;
- (void)updateStreakModel:(id)model;
- (void)updateHidden;
- (void)reloadLayout;
- (BOOL)p_shouldHidden;
- (BOOL)p_onFire;
- (UIImageView *)fireImageView;
- (UILabel *)daysLabel;
- (UIImage *)activeIconImage;
- (UIColor *)fireColor;
- (id)viewInfo;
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
@end

@interface KyoTokAWEStreakView : UIView
- (void)updateWithViewInfo:(id)viewInfo;
- (void)updateStreakModel:(id)model;
- (void)updateHidden;
- (void)reloadLayout;
- (BOOL)p_shouldHidden;
- (BOOL)p_onFire;
- (UIImageView *)fireImageView;
- (UILabel *)daysLabel;
- (UIImage *)activeIconImage;
- (UIColor *)fireColor;
- (id)viewInfo;
@end

@interface KyoTokAWEManagedStreakView : UIView
- (void)updateStreakModel:(id)model;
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

static id KyoTokStreakReadIvar(id obj, const char *name) {
    if (!obj || !name) return nil;
    Ivar iv = class_getInstanceVariable(object_getClass(obj), name);
    if (!iv) return nil;
    const char *enc = ivar_getTypeEncoding(iv);
    if (!enc || enc[0] != '@') return nil;
    return object_getIvar(obj, iv);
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

// Matches TikTok 48.3.0 Streak_Light_Level_1..5 thresholds extracted from MusicallyCore.
static NSInteger KyoTokStreakLevelForDays(NSInteger days) {
    if (days >= 200) return 5;
    if (days >= 100) return 4;
    if (days >= 30)  return 3;
    if (days >= 10)  return 2;
    return 1;
}

static UIColor *KyoTokStreakColorForLevel(NSInteger level) {
    switch (level) {
        case 5:  return [UIColor colorWithRed:0.651 green:0.337 blue:1.000 alpha:1.0]; // #A656FF
        case 4:  return [UIColor colorWithRed:0.992 green:0.129 blue:0.965 alpha:1.0]; // #FD21F6
        case 3:  return [UIColor colorWithRed:1.000 green:0.188 blue:0.329 alpha:1.0]; // #FF3054
        case 2:  return [UIColor colorWithRed:1.000 green:0.282 blue:0.059 alpha:1.0]; // #FF480F
        default: return [UIColor colorWithRed:1.000 green:0.400 blue:0.075 alpha:1.0]; // #FF6613
    }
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

static BOOL KyoTokShouldApplyVisualToView(KyoTokAWEStreakView *view, KyoTokAWEStreakViewInfo *origInfo) {
    if (![KyoTokSettings boolForKey:@"visual_streaks"]) return NO;
    BOOL hasExisting = (origInfo && [origInfo respondsToSelector:@selector(days)] && [origInfo days] > 0);
    if (hasExisting) return YES;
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

static void KyoTokEnsureVisualFlameAppearance(KyoTokAWEStreakView *view) {
    if (!view) return;
    NSInteger days = [KyoTokSettings visualStreakDays];
    NSInteger level = KyoTokStreakLevelForDays(days);
    UIColor *levelColor = KyoTokStreakColorForLevel(level);

    @try {
        UILabel *daysLbl = [view respondsToSelector:@selector(daysLabel)] ? [view daysLabel] : nil;
        if ([daysLbl isKindOfClass:[UILabel class]]) {
            NSString *text = [NSString stringWithFormat:@"%ld", (long)days];
            if (![daysLbl.text isEqualToString:text]) {
                daysLbl.text = text;
            }
            daysLbl.hidden = NO;
            UIColor *fireCol = [view respondsToSelector:@selector(fireColor)] ? [view fireColor] : nil;
            if (!fireCol) fireCol = levelColor;
            daysLbl.textColor = fireCol;
        }
        UIImageView *fireIV = [view respondsToSelector:@selector(fireImageView)] ? [view fireImageView] : nil;
        if ([fireIV isKindOfClass:[UIImageView class]]) {
            fireIV.hidden = NO;
            if (!fireIV.image) {
                UIImage *nativeImg = [view respondsToSelector:@selector(activeIconImage)] ? [view activeIconImage] : nil;
                if (nativeImg) {
                    fireIV.image = nativeImg;
                } else {
                    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:14.0 weight:UIImageSymbolWeightSemibold];
                    UIImage *sf = [[UIImage systemImageNamed:@"flame.fill" withConfiguration:cfg]
                                   imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
                    fireIV.tintColor = levelColor;
                    fireIV.image = sf;
                }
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
            [view invalidateIntrinsicContentSize];
            [view.superview setNeedsLayout];
        } else if (wasApplied) {
            objc_setAssociatedObject(view, KyoTokStreakAppliedVisualKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(view, KyoTokStreakAppliedSigKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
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
    Class streakViewCls = objc_getClass("AWEStreakView");
    if (!streakViewCls) return;
    UIView *cur = host;
    for (int depth = 0; cur && depth < 4; depth++) {
        if ([cur isKindOfClass:streakViewCls]) {
            KyoTokApplyVisualToStreakView((KyoTokAWEStreakView *)cur, force);
            if (cur != host &&
                [KyoTokSettings boolForKey:@"visual_streaks"] &&
                [[KyoTokSettings visualStreakMode] isEqualToString:@"all"] &&
                !KyoTokIsInFeedAuthorView(host)) {
                BOOL changed = NO;
                if (host.hidden) {
                    host.hidden = NO;
                    changed = YES;
                }
                if (host.alpha < 0.05) {
                    host.alpha = 1.0;
                    changed = YES;
                }
                if (changed) {
                    [host invalidateIntrinsicContentSize];
                }
            }
            return;
        }
        UIView *inner = KyoTokStreakReadIvar(cur, "innerView");
        if (!inner) inner = KyoTokStreakReadIvar(cur, "streakView");
        if (!inner || inner == cur || inner == host) return;
        cur = inner;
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
    KyoTokWeakAdd(KyoTokTrackedStreakViews(), (KyoTokAWEStreakView *)self);
    KyoTokSaveOrigViewInfo((KyoTokAWEStreakView *)self, viewInfo);
    if (!KyoTokShouldApplyVisualToView((KyoTokAWEStreakView *)self, (KyoTokAWEStreakViewInfo *)viewInfo)) {
        objc_setAssociatedObject(self, KyoTokStreakAppliedVisualKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(self, KyoTokStreakAppliedSigKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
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
    %orig(model);
    @try {
        id realInfo = [self respondsToSelector:@selector(viewInfo)] ? [self viewInfo] : nil;
        KyoTokSaveOrigViewInfo((KyoTokAWEStreakView *)self, realInfo);
        KyoTokApplyVisualToStreakView((KyoTokAWEStreakView *)self, YES);
    } @catch (__unused NSException *ex) {}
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
        KyoTokApplyVisualToStreakHost((UIView *)self, YES);
    }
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
