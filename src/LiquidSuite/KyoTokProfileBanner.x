%config(generator=internal);
#import "KyoTokLiquidSuitePrivate.h"
#import "KyoTokProfileEffects.h"

#pragma mark - Always-on Profile Banner & Video Banner Auto-Play

static void KyoTokForceABGetter(Class cls, NSString *selName, long value, BOOL isBool) {
    if (!cls || !selName.length) return;
    SEL sel = NSSelectorFromString(selName);
    Method m = class_getInstanceMethod(cls, sel);
    if (!m || method_getNumberOfArguments(m) != 2) return;
    char ret[8] = {0};
    method_getReturnType(m, ret, sizeof(ret));
    if (isBool && (ret[0] == 'B' || ret[0] == 'c')) {
        BOOL boolVal = (value != 0);
        method_setImplementation(m, imp_implementationWithBlock(^BOOL(__unused id s) { return boolVal; }));
    } else if (ret[0] == 'q' || ret[0] == 'Q' || ret[0] == 'i' || ret[0] == 'l') {
        method_setImplementation(m, imp_implementationWithBlock(^long(__unused id s) { return value; }));
    }
}

static void KyoTokConfigureGeneratedProfileABKeys(void) {
    NSMutableArray<Class> *targets = [NSMutableArray array];
    Class abClass = objc_getClass("TTKABTest");
    if (abClass) {
        Class meta = object_getClass(abClass);
        if (meta) [targets addObject:meta];
    }
    NSArray<NSString *> *names = @[
        @"ABTestCodeGen",
        @"TikTokUserProfileImplGeneratedABTestKeys",
        @"TikTokProfilePlatformImplGeneratedABTestKeys",
        @"TikTokProfilePlatformModelGeneratedABTestKeys",
        @"TikTokUserRelationImplGeneratedABTestKeys",
        @"TikTokSocialImplSwiftGeneratedABTestKeys",
    ];
    for (NSString *n in names) {
        Class c = objc_getClass(n.UTF8String);
        if (c) [targets addObject:c];
    }

    NSArray<NSString *> *alwaysBanner = @[
        @"profileEnableBg",
        @"profileBgInAllowList",
        @"profileBgEnableConsumptionGroup",
    ];
    NSArray<NSString *> *leftOnKeys = @[
        @"profileLeftAlign",
        @"profileLeftAlignOpt",
        @"enableProfileLeftAlignOpt",
        @"profileLeftAlignSecondLineTwoLinesShow",
        @"profileLeftAlignRelationInfoFontSizeOpt",
        @"profileLeftAlignBIOStyleOpt",
        @"profileLeftAlignCTAStyleOpt",
        @"profileLeftAlignAdvanceStyleOpt",
        @"profileLeftAlignPronouns",
        @"profileLeftAlignRecommendCard",
    ];
    NSArray<NSString *> *rightKeys = @[
        @"profileLeftAlignAvatarRightOpt",
        @"profileLeftAlignRightAvatarNicknameOpt",
        @"profileLeftAlignRightAvatarNicknameOptV2",
        @"profileLeftAlignRightAvatarNicknameWordbreakOpt",
    ];

    for (Class cls in targets) {
        // Profile banners are unconditionally enabled.
        for (NSString *k in alwaysBanner) {
            KyoTokForceABGetter(cls, k, 1, YES);
        }
        // Always-on left-aligned profile layout.
        for (NSString *k in leftOnKeys) {
            KyoTokForceABGetter(cls, k, 1, YES);
        }
        for (NSString *k in rightKeys) {
            KyoTokForceABGetter(cls, k, 0, YES);
        }
        KyoTokForceABGetter(cls, @"profileLeftAlignSmallAvatar", 0, YES);
        KyoTokForceABGetter(cls, @"profileLeftAlignABGroup", 11, NO);
    }
}

@interface KyoTokProfileBannerVideoView : UIView
@property (nonatomic, strong) AVQueuePlayer *player;
@property (nonatomic, strong) AVPlayerLooper *looper;
@property (nonatomic, copy) NSString *loadedURL;
@property (nonatomic, copy) NSString *awemeID;
@property (nonatomic, assign) BOOL awaitingWindow;
- (void)startWithURLString:(NSString *)urlString;
- (void)resumeIfPossible;
- (void)stopAndDetach;
@end

@implementation KyoTokProfileBannerVideoView

+ (Class)layerClass {
    return [AVPlayerLayer class];
}

+ (NSString *)tiktokUserAgent {
    NSString *ver = NSBundle.mainBundle.infoDictionary[@"CFBundleShortVersionString"] ?: @"48.2.0";
    return [NSString stringWithFormat:@"com.zhiliaoapp.musically/%@ (iPhone; iOS %@; Scale/3.00)",
            ver, UIDevice.currentDevice.systemVersion];
}

- (void)startWithURLString:(NSString *)urlString {
    if (!urlString.length) return;
    if ([urlString isEqualToString:self.loadedURL] && self.player) {
        [self resumeIfPossible];
        return;
    }
    self.loadedURL = urlString;
    BOOL isLocal = [urlString hasPrefix:@"/"];
    NSURL *url = isLocal ? [NSURL fileURLWithPath:urlString] : [NSURL URLWithString:urlString];
    if (!url) return;

    NSDictionary *opts = isLocal ? nil : @{
        @"AVURLAssetHTTPHeaderFieldsKey": @{ @"User-Agent": [KyoTokProfileBannerVideoView tiktokUserAgent] }
    };
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:url options:opts];
    AVPlayerItem *item = [AVPlayerItem playerItemWithAsset:asset];

    if (self.player) {
        [self.player pause];
        [self.looper disableLooping];
    }
    self.player = [AVQueuePlayer queuePlayerWithItems:@[]];
    self.player.muted = YES;
    self.player.preventsDisplaySleepDuringVideoPlayback = NO;
    self.looper = [AVPlayerLooper playerLooperWithPlayer:self.player templateItem:item];

    AVPlayerLayer *layer = (AVPlayerLayer *)self.layer;
    layer.videoGravity = AVLayerVideoGravityResizeAspectFill;
    layer.player = self.player;
    self.alpha = 0.0;
    [self.player play];

    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((isLocal ? 0.03 : 0.08) * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [weakSelf revealWhenReadyAttempt:0];
    });
}

- (void)revealWhenReadyAttempt:(NSInteger)attempt {
    if (!self.player) return;
    AVPlayerLayer *layer = (AVPlayerLayer *)self.layer;
    if (layer.isReadyForDisplay) {
        [UIView animateWithDuration:0.30
                              delay:0.0
                            options:UIViewAnimationOptionCurveEaseOut
                         animations:^{
            self.alpha = 1.0;
        } completion:nil];
        return;
    }
    if (!self.window) {
        self.awaitingWindow = YES;
        return;
    }
    AVPlayerItem *cur = self.player.currentItem;
    if (cur.status == AVPlayerItemStatusFailed || attempt > 90) {
        return;
    }
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [weakSelf revealWhenReadyAttempt:attempt + 1];
    });
}

- (void)resumeIfPossible {
    if (self.window && UIApplication.sharedApplication.applicationState == UIApplicationStateActive) {
        [self.player play];
    }
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window) {
        [self.player pause];
        return;
    }
    [self resumeIfPossible];
    if (self.awaitingWindow) {
        self.awaitingWindow = NO;
        [self revealWhenReadyAttempt:0];
    }
}

- (void)stopAndDetach {
    [self.player pause];
    [self.looper disableLooping];
    ((AVPlayerLayer *)self.layer).player = nil;
    self.player = nil;
    self.looper = nil;
    [self removeFromSuperview];
}

@end

static const void *KyoTokBannerPlayerKey = &KyoTokBannerPlayerKey;
static const void *KyoTokBannerCompBoxKey = &KyoTokBannerCompBoxKey;

@interface KyoTokBannerCompBox : NSObject
@property (nonatomic, weak) id component;
@end

@implementation KyoTokBannerCompBox
@end

static NSString *KyoTokBannerCacheDirectory(void) {
    static NSString *dir;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSString *caches = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;
        dir = [caches stringByAppendingPathComponent:@"kyotok-banners"];
        [NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    });
    return dir;
}

static NSString *KyoTokBannerCachePath(NSString *awemeID) {
    if (![awemeID isKindOfClass:[NSString class]] || !awemeID.length || awemeID.length > 32) return nil;
    if ([awemeID rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location != NSNotFound) {
        return nil;
    }
    return [KyoTokBannerCacheDirectory() stringByAppendingPathComponent:[awemeID stringByAppendingPathExtension:@"mp4"]];
}

static NSString *KyoTokBannerExistingCacheFile(NSString *awemeID) {
    NSString *path = KyoTokBannerCachePath(awemeID);
    if (!path) return nil;
    NSDictionary *attrs = [NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];
    return (attrs && attrs.fileSize > 4096) ? path : nil;
}

static void KyoTokTrimBannerCache(void) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *dir = KyoTokBannerCacheDirectory();
    NSArray<NSString *> *names = [fm contentsOfDirectoryAtPath:dir error:nil] ?: @[];
    if (names.count <= 12) return;
    NSMutableArray<NSArray *> *entries = [NSMutableArray array];
    for (NSString *n in names) {
        NSString *p = [dir stringByAppendingPathComponent:n];
        NSDate *dt = [fm attributesOfItemAtPath:p error:nil].fileModificationDate ?: NSDate.distantPast;
        [entries addObject:@[ dt, p ]];
    }
    [entries sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) {
        return [b[0] compare:a[0]];
    }];
    for (NSUInteger i = 12; i < entries.count; i++) {
        [fm removeItemAtPath:entries[i][1] error:nil];
    }
}

static void KyoTokCacheBannerVideo(NSString *awemeID, NSString *urlString) {
    NSString *dest = KyoTokBannerCachePath(awemeID);
    if (!dest || ![urlString hasPrefix:@"http"] || KyoTokBannerExistingCacheFile(awemeID)) return;
    static NSMutableSet<NSString *> *inFlight;
    static NSURLSession *session;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inFlight = [NSMutableSet set];
        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration defaultSessionConfiguration];
        cfg.HTTPAdditionalHeaders = @{ @"User-Agent": [KyoTokProfileBannerVideoView tiktokUserAgent] };
        cfg.timeoutIntervalForRequest = 20.0;
        session = [NSURLSession sessionWithConfiguration:cfg];
    });
    @synchronized(inFlight) {
        if ([inFlight containsObject:awemeID]) return;
        [inFlight addObject:awemeID];
    }
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) return;
    NSURLSessionDownloadTask *task =
        [session downloadTaskWithURL:url
                   completionHandler:^(NSURL *tmp, NSURLResponse *resp, NSError *err) {
        NSInteger code = [resp isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)resp).statusCode : 0;
        if (tmp && !err && code >= 200 && code < 300) {
            NSString *part = [dest stringByAppendingString:@".part"];
            NSFileManager *fm = NSFileManager.defaultManager;
            [fm removeItemAtPath:part error:nil];
            if ([fm moveItemAtURL:tmp toURL:[NSURL fileURLWithPath:part] error:nil]) {
                [fm removeItemAtPath:dest error:nil];
                [fm moveItemAtPath:part toPath:dest error:nil];
                KyoTokTrimBannerCache();
            }
        }
        @synchronized(inFlight) {
            [inFlight removeObject:awemeID];
        }
    }];
    [task resume];
}

static NSString *KyoTokExtractPlayURLFromAweme(id aweme) {
    if (!aweme) return nil;
    id video = KyoTokSafeValue(aweme, @"video");
    if (!video) return nil;
    for (NSString *prop in @[ @"playURL", @"h264URL", @"playLowBitURL" ]) {
        id model = KyoTokSafeValue(video, prop);
        for (NSString *listKey in @[ @"originURLList", @"URLList", @"urlList" ]) {
            id list = KyoTokSafeValue(model, listKey);
            if ([list isKindOfClass:[NSArray class]]) {
                for (id item in (NSArray *)list) {
                    if ([item isKindOfClass:[NSString class]] && [(NSString *)item hasPrefix:@"http"]) {
                        return (NSString *)item;
                    }
                }
            }
        }
    }
    return nil;
}

static void KyoTokUnhideBannerComponent(id comp) {
    if (!comp) return;
    SEL showSel = @selector(shouldComponentShow);
    SEL hideSel = NSSelectorFromString(@"setHidden:forReason:animation:");
    if (![comp respondsToSelector:showSel] || ![comp respondsToSelector:hideSel]) return;
    BOOL shouldShow = NO;
    NSSet *reasons = nil;
    @try {
        shouldShow = [comp shouldComponentShow];
        id rawReasons = KyoTokSafeValue(comp, @"currentHideStateChangeReasons");
        if ([rawReasons isKindOfClass:[NSSet class]]) {
            reasons = [(NSSet *)rawReasons copy];
        }
    } @catch (__unused NSException *ex) {
        return;
    }
    if (!shouldShow || reasons.count == 0) return;

    Method m = class_getInstanceMethod(object_getClass(comp), hideSel);
    if (!m) return;
    char argType[16] = {0};
    method_getArgumentType(m, 3, argType, sizeof(argType));
    NSMethodSignature *sig = [comp methodSignatureForSelector:hideSel];
    if (!sig) return;

    for (id reason in reasons) {
        @try {
            NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
            inv.target = comp;
            inv.selector = hideSel;
            BOOL hideFlag = NO;
            BOOL animatedFlag = NO;
            [inv setArgument:&hideFlag atIndex:2];
            if (argType[0] == '@') {
                id r = reason;
                [inv setArgument:&r atIndex:3];
            } else if ([reason respondsToSelector:@selector(longLongValue)]) {
                long long num = [reason longLongValue];
                [inv setArgument:&num atIndex:3];
            } else {
                continue;
            }
            [inv setArgument:&animatedFlag atIndex:4];
            [inv invoke];
        } @catch (__unused NSException *ex) {}
    }
}

static NSMutableDictionary<NSString *, id> *KyoTokBannerAwemeCache(void) {
    static NSMutableDictionary<NSString *, id> *cache;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cache = [NSMutableDictionary dictionary];
    });
    return cache;
}

static void KyoTokUpdateBannerInlinePlayer(id comp);

static id KyoTokFetchBannerAwemeIfNeeded(NSString *awemeID, id comp) {
    if (!awemeID.length) return nil;
    NSMutableDictionary *cache = KyoTokBannerAwemeCache();
    id cached = cache[awemeID];
    if (cached) return cached;

    static NSMutableSet<NSString *> *asked;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        asked = [NSMutableSet set];
    });
    @synchronized(asked) {
        if ([asked containsObject:awemeID]) return nil;
        [asked addObject:awemeID];
    }

    Class mgrCls = objc_getClass("AWEAwemeManager");
    if (!mgrCls || ![mgrCls respondsToSelector:@selector(requestAwemeItemWithID:completion:)]) return nil;
    __weak id weakComp = comp;
    [mgrCls requestAwemeItemWithID:awemeID completion:^(id aweme, __unused NSError *error) {
        Class modelCls = objc_getClass("AWEAwemeModel");
        if (!aweme || !modelCls || ![aweme isKindOfClass:modelCls]) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            NSMutableDictionary *c = KyoTokBannerAwemeCache();
            if (c.count >= 16) [c removeAllObjects];
            c[awemeID] = aweme;
            id strongComp = weakComp;
            if (strongComp) KyoTokUpdateBannerInlinePlayer(strongComp);
        });
    }];
    return nil;
}

static void KyoTokUpdateBannerInlinePlayer(id comp) {
    if (!comp) return;
    @try {
        UIView *bgView = KyoTokReadObjectIvar(comp, "backgroundView");
        if (![bgView isKindOfClass:[UIView class]] || !bgView.window) return;

        KyoTokProfileBannerVideoView *playerView = objc_getAssociatedObject(comp, KyoTokBannerPlayerKey);
        id info = KyoTokReadObjectIvar(comp, "backgroundInfo");
        id videoInfo = info ? KyoTokReadObjectIvar(info, "videoInfo") : nil;
        id aweme = videoInfo ? KyoTokReadObjectIvar(videoInfo, "awemeInfo") : nil;
        id aidObj = videoInfo ? KyoTokSafeValue(videoInfo, @"awemeId") : nil;
        NSString *awemeID = [aidObj isKindOfClass:[NSString class]] ? aidObj : nil;
        if (!awemeID.length && aweme) {
            id a2 = KyoTokSafeValue(aweme, @"awemeId");
            if ([a2 isKindOfClass:[NSString class]]) awemeID = a2;
        }

        NSString *cachedFile = KyoTokBannerExistingCacheFile(awemeID);
        if (!cachedFile && !aweme && awemeID.length) {
            aweme = KyoTokFetchBannerAwemeIfNeeded(awemeID, comp);
            if (!aweme) return;
        }

        NSString *playURL = cachedFile ?: KyoTokExtractPlayURLFromAweme(aweme);
        if (![playURL hasPrefix:@"http"] && ![playURL hasPrefix:@"/"]) {
            if (playerView) {
                [playerView stopAndDetach];
                objc_setAssociatedObject(comp, KyoTokBannerPlayerKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            return;
        }

        // Step aside when TikTok opens its own native full-screen video banner preview.
        Class nativeVideoCls = NSClassFromString(@"_TtC21TikTokUserProfileImpl43TTKProfileBackgroundVideoPreviewContentView");
        if (nativeVideoCls) {
            for (UIView *sub in bgView.subviews) {
                if ([sub isKindOfClass:nativeVideoCls] && !sub.hidden && sub.alpha > 0.05) {
                    if (playerView) {
                        [playerView stopAndDetach];
                        objc_setAssociatedObject(comp, KyoTokBannerPlayerKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                    }
                    return;
                }
            }
        }

        if (!playerView) {
            playerView = [[KyoTokProfileBannerVideoView alloc] initWithFrame:bgView.bounds];
            playerView.userInteractionEnabled = NO;
            objc_setAssociatedObject(comp, KyoTokBannerPlayerKey, playerView, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }

        UIView *still = KyoTokReadObjectIvar(bgView, "$__lazy_storage_$_imageView");
        if (![still isKindOfClass:[UIView class]] || !still.superview ||
            CGRectGetWidth(still.bounds) < 40.0 || CGRectGetHeight(still.bounds) < 20.0) {
            still = nil;
            for (UIView *sub in bgView.subviews) {
                if ([sub isKindOfClass:[UIImageView class]] &&
                    ((UIImageView *)sub).image != nil &&
                    CGRectGetWidth(sub.bounds) >= CGRectGetWidth(bgView.bounds) * 0.8) {
                    still = sub;
                    break;
                }
            }
        }

        UIView *host = still.superview ?: bgView;
        if (playerView.superview != host) {
            [host addSubview:playerView];
        }
        CGFloat stripH = MIN(CGRectGetHeight(bgView.bounds), round(CGRectGetWidth(bgView.bounds) * 0.62));
        if (still && still.superview == host && CGRectGetHeight(still.bounds) <= stripH * 1.15) {
            NSUInteger stillIdx = [host.subviews indexOfObject:still];
            NSUInteger playerIdx = [host.subviews indexOfObject:playerView];
            if (stillIdx != NSNotFound && playerIdx != stillIdx + 1) {
                [host insertSubview:playerView aboveSubview:still];
            }
            playerView.frame = still.frame;
            playerView.transform = still.transform;
            playerView.layer.cornerRadius = still.layer.cornerRadius;
            playerView.clipsToBounds = YES;
            playerView.autoresizingMask = still.autoresizingMask;
        } else {
            playerView.transform = CGAffineTransformIdentity;
            playerView.frame = CGRectMake(0.0, 0.0, CGRectGetWidth(bgView.bounds), stripH);
            playerView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleBottomMargin;
            playerView.clipsToBounds = YES;
            if (still && still.superview == bgView) {
                [bgView insertSubview:playerView aboveSubview:still];
            } else {
                [bgView sendSubviewToBack:playerView];
            }
        }

        KyoTokBannerCompBox *box = [KyoTokBannerCompBox new];
        box.component = comp;
        objc_setAssociatedObject(bgView, KyoTokBannerCompBoxKey, box, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        if ([playURL hasPrefix:@"/"] || !awemeID.length) {
            playerView.awemeID = awemeID;
            [playerView startWithURLString:playURL];
        } else if (![playerView.awemeID isEqualToString:awemeID] || !playerView.player) {
            playerView.awemeID = awemeID;
            [playerView startWithURLString:playURL];
            KyoTokCacheBannerVideo(awemeID, playURL);
        }
    } @catch (__unused NSException *ex) {}
}

#pragma mark - Hook groups

%group AlwaysOnBannerHooks

%hook TTKProfileBackGroundComponent

- (void)componentDataDidUpdate:(id)data {
    %orig(data);
    __weak id weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        id strongSelf = weakSelf;
        if (strongSelf) KyoTokUnhideBannerComponent(strongSelf);
    });
}

- (void)updateUI {
    %orig;
    KyoTokUnhideBannerComponent(self);
    __weak id weakSelf = self;
    for (NSNumber *delay in @[ @0.15, @0.55, @1.25, @2.4 ]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            id strongSelf = weakSelf;
            if (strongSelf) KyoTokUpdateBannerInlinePlayer(strongSelf);
        });
    }
}

- (void)componentUnmount {
    KyoTokProfileBannerVideoView *playerView = objc_getAssociatedObject(self, KyoTokBannerPlayerKey);
    [playerView stopAndDetach];
    objc_setAssociatedObject(self, KyoTokBannerPlayerKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    %orig;
}

- (void)handleAppWillResignActive {
    %orig;
    KyoTokProfileBannerVideoView *playerView = objc_getAssociatedObject(self, KyoTokBannerPlayerKey);
    [playerView.player pause];
}

- (void)handleAppDidBecomeActive {
    %orig;
    KyoTokProfileBannerVideoView *playerView = objc_getAssociatedObject(self, KyoTokBannerPlayerKey);
    [playerView resumeIfPossible];
}

%end

%hook TTKProfileBackgroundView

- (void)didMoveToWindow {
    %orig;
    UIView *view = (UIView *)self;
    if (!view.window) return;
    KyoTokBannerCompBox *box = objc_getAssociatedObject(view, KyoTokBannerCompBoxKey);
    __weak id weakComp = box.component;
    if (!weakComp) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        id comp = weakComp;
        if (comp) KyoTokUpdateBannerInlinePlayer(comp);
    });
}

- (void)layoutSubviews {
    %orig;
    UIView *view = (UIView *)self;
    KyoTokBannerCompBox *box = objc_getAssociatedObject(view, KyoTokBannerCompBoxKey);
    id comp = box.component;
    KyoTokProfileBannerVideoView *playerView = comp ? objc_getAssociatedObject(comp, KyoTokBannerPlayerKey) : nil;
    if (!playerView) return;
    if (!playerView.superview || ![playerView isDescendantOfView:view]) {
        __weak id weakComp = comp;
        dispatch_async(dispatch_get_main_queue(), ^{
            id strongComp = weakComp;
            if (strongComp) KyoTokUpdateBannerInlinePlayer(strongComp);
        });
        return;
    }
    UIView *still = KyoTokReadObjectIvar(view, "$__lazy_storage_$_imageView");
    CGFloat stripH = MIN(CGRectGetHeight(view.bounds), round(CGRectGetWidth(view.bounds) * 0.62));
    if ([still isKindOfClass:[UIView class]] && still.superview == playerView.superview &&
        CGRectGetHeight(still.bounds) <= stripH * 1.15 &&
        !CGRectEqualToRect(still.frame, playerView.frame)) {
        playerView.frame = still.frame;
        playerView.transform = still.transform;
    }
}

%end

%end


%group ProfileEffectHooks

%hook TTKProfileHomeViewController

- (void)viewDidLoad {
    %orig;
    KyoTokAttachProfileEffectToVC((UIViewController *)self);
}

- (void)viewWillAppear:(BOOL)animated {
    %orig(animated);
    KyoTokSetProfileEffectActiveForVC((UIViewController *)self, YES);
}

- (void)viewWillDisappear:(BOOL)animated {
    %orig(animated);
    KyoTokSetProfileEffectActiveForVC((UIViewController *)self, NO);
}

- (void)viewDidLayoutSubviews {
    %orig;
    KyoTokLayoutProfileEffectInVC((UIViewController *)self);
}

%end

%hook TTKProfileOtherViewController

- (void)viewDidLoad {
    %orig;
    KyoTokAttachProfileEffectToVC((UIViewController *)self);
}

- (void)viewWillAppear:(BOOL)animated {
    %orig(animated);
    KyoTokSetProfileEffectActiveForVC((UIViewController *)self, YES);
}

- (void)viewWillDisappear:(BOOL)animated {
    %orig(animated);
    KyoTokSetProfileEffectActiveForVC((UIViewController *)self, NO);
}

- (void)viewDidLayoutSubviews {
    %orig;
    KyoTokLayoutProfileEffectInVC((UIViewController *)self);
}

%end

%end


void KyoTokInitProfileBannerHooks(void) {
    // Configure always-on profile banners & default-on left-aligned profile layout.
    KyoTokConfigureGeneratedProfileABKeys();

    Class bgCompCls = objc_getClass("TTKProfileBackGroundComponent")
        ?: objc_getClass("_TtC25TikTokProfilePlatformImpl29TTKProfileBackGroundComponent");
    Class bgViewCls = objc_getClass("TTKProfileBackgroundView")
        ?: objc_getClass("_TtC25TikTokProfilePlatformImpl24TTKProfileBackgroundView");
    if (bgCompCls && bgViewCls) {
        %init(AlwaysOnBannerHooks,
              TTKProfileBackGroundComponent = bgCompCls,
              TTKProfileBackgroundView = bgViewCls);
    }

    if (objc_getClass("TTKProfileHomeViewController") &&
        objc_getClass("TTKProfileOtherViewController")) {
        %init(ProfileEffectHooks);
    }
}
