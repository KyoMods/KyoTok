%config(generator=internal);
#import "KyoTokHooksPrivate.h"
#import "KyoTokL10n.h"
#import "KyoTokMediaExport.h"
#import "KyoTokUIPrivate.h"

static CFTimeInterval KyoTokLastUserSpeedSelectTime = 0.0;
static volatile BOOL KyoTokAppIsBackgrounding = NO;
static volatile BOOL KyoTokWasPlayingBeforeBackground = NO;
static volatile BOOL KyoTokLastKnownPlaying = NO;

// Mute-on-launch state (disarmed on first hardware volume change or tap on unmute pill).
static volatile BOOL KyoTokLaunchMuteActive = NO;
static volatile BOOL KyoTokSettingUnmuteNow = NO;

// Hold-speed gesture state (temporary boost while edge is held; respects remember_speed).
static volatile BOOL KyoTokHoldSpeedActive = NO;
static volatile BOOL KyoTokNativeLongPressSpeedActive = NO;
static double KyoTokPreHoldPlaybackRate = 1.0;
static const void *KyoTokHoldSpeedGestureKey = &KyoTokHoldSpeedGestureKey;
static const void *KyoTokHoldSpeedDelegateKey = &KyoTokHoldSpeedDelegateKey;

@interface KyoTokVolumeObserver : NSObject
@property (nonatomic, assign) float initialVolume;
@end

@implementation KyoTokVolumeObserver

- (void)observeValueForKeyPath:(NSString *)keyPath
                      ofObject:(id)object
                        change:(NSDictionary<NSKeyValueChangeKey, id> *)change
                       context:(void *)context {
    if (![keyPath isEqualToString:@"outputVolume"]) return;
    if (!KyoTokLaunchMuteActive) return;
    NSNumber *newVal = change[NSKeyValueChangeNewKey];
    if ([newVal isKindOfClass:[NSNumber class]] && fabsf(newVal.floatValue - self.initialVolume) > 0.005f) {
        KyoTokDisarmLaunchMute(YES);
    }
}

@end

static KyoTokVolumeObserver *KyoTokSharedVolumeObserver = nil;

BOOL KyoTokIsLaunchMuteActive(void) {
    return KyoTokLaunchMuteActive;
}

static void KyoTokApplyMuteToAllPlayers(BOOL muted) {
    KyoTokSettingUnmuteNow = !muted;
    @try {
        for (TTVideoEngine *engine in KyoTokWeakAll(KyoTokActiveVideoEngines())) {
            if ([engine respondsToSelector:@selector(setMuted:)]) [engine setMuted:muted];
        }
        for (TTKMediaVideoPlayerController *vc in KyoTokWeakAll(KyoTokActiveMediaControllers())) {
            if ([vc respondsToSelector:@selector(setMuted:)]) [vc setMuted:muted];
        }
        for (TTKMainPlayer *mp in KyoTokWeakAll(KyoTokActiveMainPlayers())) {
            if ([mp respondsToSelector:@selector(setMuted:)]) [mp setMuted:muted];
        }
        for (TTKMainOwnPlayer *op in KyoTokWeakAll(KyoTokActiveMainOwnPlayers())) {
            if ([op respondsToSelector:@selector(setMuted:)]) [op setMuted:muted];
            if ([op respondsToSelector:@selector(vod_setMuted:)]) [op vod_setMuted:muted];
            if ([op respondsToSelector:@selector(core_setMuted:)]) [op core_setMuted:muted];
        }
        for (IESOwnPlayerWrapper *wrap in KyoTokWeakAll(KyoTokActiveOwnWrappers())) {
            if ([wrap respondsToSelector:@selector(setMute:)]) [wrap setMute:muted];
        }
    } @finally {
        KyoTokSettingUnmuteNow = NO;
    }
}

void KyoTokDisarmLaunchMute(BOOL showToast) {
    if (!KyoTokLaunchMuteActive) return;
    KyoTokLaunchMuteActive = NO;
    dispatch_async(dispatch_get_main_queue(), ^{
        KyoTokApplyMuteToAllPlayers(NO);
        [KyoTokGlassPanel setLaunchMutePillVisible:NO];
        if (showToast) {
            [KyoTokGlassPanel showToast:KyoTokL(@"Звук включён", @"Audio unmuted")];
        }
    });
}

static double KyoTokCurrentActivePlaybackRate(void) {
    for (TTKMediaVideoPlayerController *player in KyoTokWeakAll(KyoTokActiveMediaControllers())) {
        if (![player isPlaying]) continue;
        double rate = [player playbackRate];
        if (rate >= 0.5 && rate <= 3.0) return rate;
    }
    for (TTVideoEngine *engine in KyoTokWeakAll(KyoTokActiveVideoEngines())) {
        double rate = [engine playbackSpeed];
        if (rate >= 0.5 && rate <= 3.0) return rate;
    }
    return 1.0;
}

static void KyoTokSetPlaybackRateOnAllPlayers(double rate) {
    for (TTVideoEngine *engine in KyoTokWeakAll(KyoTokActiveVideoEngines())) {
        if ([engine respondsToSelector:@selector(setPlaybackSpeed:)]) {
            [engine setPlaybackSpeed:rate];
        }
    }
    for (TTKMediaVideoPlayerController *vc in KyoTokWeakAll(KyoTokActiveMediaControllers())) {
        if ([vc respondsToSelector:@selector(setPlaybackRate:)]) {
            [vc setPlaybackRate:rate];
        }
    }
    for (TTKMainOwnPlayer *op in KyoTokWeakAll(KyoTokActiveMainOwnPlayers())) {
        if ([op respondsToSelector:@selector(setPlaybackSpeed:)]) {
            [op setPlaybackSpeed:rate];
        }
    }
}

static void KyoTokCapturePreHoldRate(void) {
    if (KyoTokHoldSpeedActive) return;
    double baseline = [KyoTokSettings boolForKey:@"remember_speed"]
        ? [KyoTokSettings savedPlaybackRate] : KyoTokCurrentActivePlaybackRate();
    KyoTokPreHoldPlaybackRate = (baseline >= 0.5 && baseline <= 3.0) ? baseline : 1.0;
}

static void KyoTokApplyHoldSpeed(BOOL active) {
    if (active) {
        KyoTokHoldSpeedActive = YES;
        double target = [KyoTokSettings holdPlaybackRate];
        KyoTokSetPlaybackRateOnAllPlayers(target);
        [KyoTokGlassPanel setHoldSpeedIndicatorRate:target visible:YES];
    } else {
        if (!KyoTokHoldSpeedActive) return;
        KyoTokHoldSpeedActive = NO;
        double restore = [KyoTokSettings boolForKey:@"remember_speed"]
            ? [KyoTokSettings savedPlaybackRate]
            : KyoTokPreHoldPlaybackRate;
        if (restore < 0.5 || restore > 3.0) restore = 1.0;
        KyoTokLastUserSpeedSelectTime = CACurrentMediaTime();
        KyoTokSetPlaybackRateOnAllPlayers(restore);
        [KyoTokGlassPanel setHoldSpeedIndicatorRate:0.0 visible:NO];
    }
}

void KyoTokCancelHoldSpeed(void) {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ KyoTokCancelHoldSpeed(); });
        return;
    }
    KyoTokNativeLongPressSpeedActive = NO;
    KyoTokApplyHoldSpeed(NO);
}

@interface KyoTokHoldSpeedGestureDelegate : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *hostView;
@property (nonatomic) CGPoint holdOrigin;
@end

@implementation KyoTokHoldSpeedGestureDelegate

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    if (![KyoTokSettings boolForKey:@"hold_speed_enabled"]) return NO;
    if (KyoTokNativeLongPressSpeedActive) return NO;
    UIView *host = self.hostView;
    if (!host || !host.window) return NO;
    CGSize sz = host.bounds.size;
    if (sz.width < 120.0 || sz.height < 200.0) return NO;

    CGPoint pt = [touch locationInView:host];
    // Only outer 14% left/right edges, safely away from top bar & bottom captions/dock.
    BOOL inSideEdge = (pt.x <= sz.width * 0.14) || (pt.x >= sz.width * 0.86);
    BOOL inVerticalBand = (pt.y >= sz.height * 0.16) && (pt.y <= sz.height * 0.78);
    if (!inSideEdge || !inVerticalBand) return NO;

    // Never steal touches from buttons, right-rail icons, or the spinning music disc.
    UIView *cur = touch.view;
    for (int depth = 0; cur && depth < 6 && cur != host; depth++, cur = cur.superview) {
        if ([cur isKindOfClass:[UIControl class]] ||
            [cur isKindOfClass:%c(AWEFeedVideoButton)] ||
            [cur isKindOfClass:objc_getClass("AWEPlayInteractionMusicView")]) {
            return NO;
        }
    }
    return YES;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
    if ([other isKindOfClass:[UIPanGestureRecognizer class]]) {
        return YES;
    }
    return NO;
}

- (void)handleEdgeLongPress:(UILongPressGestureRecognizer *)gr {
    if (![KyoTokSettings boolForKey:@"hold_speed_enabled"]) {
        if (KyoTokHoldSpeedActive && !KyoTokNativeLongPressSpeedActive) {
            KyoTokApplyHoldSpeed(NO);
        }
        return;
    }
    if (KyoTokNativeLongPressSpeedActive) return;

    if (gr.state == UIGestureRecognizerStateBegan) {
        self.holdOrigin = [gr locationInView:self.hostView];
        KyoTokCapturePreHoldRate();
        UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
        [h impactOccurred];
        KyoTokApplyHoldSpeed(YES);
    } else if (gr.state == UIGestureRecognizerStateChanged) {
        CGPoint current = [gr locationInView:self.hostView];
        if (hypot(current.x - self.holdOrigin.x, current.y - self.holdOrigin.y) > gr.allowableMovement) {
            KyoTokApplyHoldSpeed(NO);
        }
    } else if (gr.state == UIGestureRecognizerStateEnded ||
               gr.state == UIGestureRecognizerStateCancelled ||
               gr.state == UIGestureRecognizerStateFailed) {
        KyoTokApplyHoldSpeed(NO);
    }
}

@end

void KyoTokInstallHoldSpeedGestureOnFeedVC(AWEAwemeBaseViewController *vc) {
    if (!vc || !vc.isViewLoaded || !vc.view) return;
    if (objc_getAssociatedObject(vc.view, KyoTokHoldSpeedGestureKey)) return;

    KyoTokHoldSpeedGestureDelegate *del = [KyoTokHoldSpeedGestureDelegate new];
    del.hostView = vc.view;
    UILongPressGestureRecognizer *lp =
        [[UILongPressGestureRecognizer alloc] initWithTarget:del action:@selector(handleEdgeLongPress:)];
    lp.minimumPressDuration = 0.42;
    lp.allowableMovement = 14.0;
    lp.cancelsTouchesInView = NO;
    lp.delegate = del;
    [vc.view addGestureRecognizer:lp];
    objc_setAssociatedObject(vc.view, KyoTokHoldSpeedDelegateKey, del, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(vc.view, KyoTokHoldSpeedGestureKey, lp, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

void KyoTokEnsureBackgroundAudioSession(void) {
    if (![KyoTokSettings boolForKey:@"background_play"]) return;
    AVAudioSession *session = [AVAudioSession sharedInstance];
    AVAudioSessionCategory current = session.category;
    if (![current isEqualToString:AVAudioSessionCategoryPlayAndRecord] &&
        ![current isEqualToString:AVAudioSessionCategoryRecord]) {
        [session setCategory:AVAudioSessionCategoryPlayback withOptions:0 error:nil];
    }
    [session setActive:YES error:nil];
}

static BOOL KyoTokHasActivePlayingPlayer(void) {
    for (TTKMediaVideoPlayerController *vc in KyoTokWeakAll(KyoTokActiveMediaControllers())) {
        if ([vc respondsToSelector:@selector(isPlaying)] && [vc isPlaying]) return YES;
    }
    for (TTKMainOwnPlayer *p in KyoTokWeakAll(KyoTokActiveMainOwnPlayers())) {
        if ([p respondsToSelector:@selector(isPlaying)] && [p isPlaying]) return YES;
    }
    for (TTKMainPlayer *p in KyoTokWeakAll(KyoTokActiveMainPlayers())) {
        if ([p respondsToSelector:@selector(isPlaying)] && [p isPlaying]) return YES;
    }
    return NO;
}

static BOOL KyoTokShouldIgnoreBackgroundPause(void) {
    if (![KyoTokSettings boolForKey:@"background_play"]) return NO;
    return KyoTokAppIsBackgrounding && (KyoTokWasPlayingBeforeBackground || KyoTokLastKnownPlaying);
}

void KyoTokHandleAppWillResignActive(void) {
    KyoTokCancelHoldSpeed();
    if (![KyoTokSettings boolForKey:@"background_play"]) return;
    if (!KyoTokAppIsBackgrounding) {
        KyoTokWasPlayingBeforeBackground = KyoTokLastKnownPlaying || KyoTokHasActivePlayingPlayer();
        KyoTokAppIsBackgrounding = YES;
    }
    if (KyoTokWasPlayingBeforeBackground) {
        KyoTokEnsureBackgroundAudioSession();
    }
}

void KyoTokHandleAppDidEnterBackground(void) {
    if (![KyoTokSettings boolForKey:@"background_play"]) return;
    if (!KyoTokAppIsBackgrounding) {
        KyoTokWasPlayingBeforeBackground = KyoTokLastKnownPlaying || KyoTokHasActivePlayingPlayer();
        KyoTokAppIsBackgrounding = YES;
    }
    // Always stop OpenGL/Metal rendering in background so iOS never kills the process for GPU use.
    Class engineCls = %c(TTVideoEngine);
    if ([engineCls respondsToSelector:@selector(stopOpenGLESActivity)]) {
        [engineCls stopOpenGLESActivity];
    }
    if (!KyoTokWasPlayingBeforeBackground) {
        return;
    }
    KyoTokEnsureBackgroundAudioSession();
    AVAudioSession *sess = [AVAudioSession sharedInstance];
    os_log(OS_LOG_DEFAULT, "KyoTok bg-play enter: cat=%{public}@ opts=%lu",
           sess.category, (unsigned long)sess.categoryOptions);
    // Re-assert exclusive Playback audio session shortly after background transition in case
    // TikTok's own observers switched category to Ambient/SoloAmbient (which suspends at ~5s).
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (KyoTokAppIsBackgrounding && KyoTokWasPlayingBeforeBackground) {
            KyoTokEnsureBackgroundAudioSession();
        }
    });
}

void KyoTokHandleAppWillEnterForeground(void) {
    BOOL wasBg = KyoTokAppIsBackgrounding;
    KyoTokAppIsBackgrounding = NO;
    KyoTokWasPlayingBeforeBackground = NO;
    if (!wasBg) return;
    Class engineCls = %c(TTVideoEngine);
    if ([engineCls respondsToSelector:@selector(startOpenGLESActivity)]) {
        [engineCls startOpenGLESActivity];
    }
}


void KyoTokApplyLiveVideoEngineSettings(void) {
    BOOL bgPlay = [KyoTokSettings boolForKey:@"background_play"];
    BOOL fillScreen = [KyoTokSettings boolForKey:@"fill_screen"];
    NSInteger mode = fillScreen ? 2 : 1;

    for (TTVideoEngine *engine in KyoTokWeakAll(KyoTokActiveVideoEngines())) {
        if ([engine respondsToSelector:@selector(setIsEnableBackGroundPlay:)]) {
            [engine setIsEnableBackGroundPlay:bgPlay];
        }
        if ([engine respondsToSelector:@selector(setScaleMode:)]) {
            [engine setScaleMode:mode];
        }
    }
    for (TTKMediaVideoPlayerController *vc in KyoTokWeakAll(KyoTokActiveMediaControllers())) {
        if ([vc respondsToSelector:@selector(setScalingMode:)]) {
            [vc setScalingMode:mode];
        }
    }
    for (TTKMediaPlayerRuntime *rt in KyoTokWeakAll(KyoTokActivePlayerRuntimes())) {
        if ([rt respondsToSelector:@selector(setScalingMode:)]) {
            [rt setScalingMode:mode];
        }
        if ([rt respondsToSelector:@selector(setScaleMode:)]) {
            [rt setScaleMode:mode];
        }
    }
    for (TTKMediaPlayerEngineComponent *comp in KyoTokWeakAll(KyoTokActiveEngineComponents())) {
        if ([comp respondsToSelector:@selector(setScaleMode:)]) {
            [comp setScaleMode:mode];
        }
    }
    for (TTKMainPlayer *mp in KyoTokWeakAll(KyoTokActiveMainPlayers())) {
        if ([mp respondsToSelector:@selector(setPlayerViewScaleMode:)]) {
            [mp setPlayerViewScaleMode:mode];
        }
    }
    for (TTKMainOwnPlayer *op in KyoTokWeakAll(KyoTokActiveMainOwnPlayers())) {
        if ([op respondsToSelector:@selector(setScalingMode:)]) {
            [op setScalingMode:mode];
        }
    }
    for (IESOwnPlayerWrapper *wrap in KyoTokWeakAll(KyoTokActiveOwnWrappers())) {
        if ([wrap respondsToSelector:@selector(setScalingMode:)]) {
            [wrap setScalingMode:mode];
        }
    }
    for (TTKFeedInteractionPlayerContainerElement *container in KyoTokWeakAll(KyoTokActivePlayerContainers())) {
        if ([container respondsToSelector:@selector(setAppliedPlayerScalingModeValue:)]) {
            [container setAppliedPlayerScalingModeValue:nil];
        }
        if ([container respondsToSelector:@selector(p_syncPlayerScalingModeForCurrentSizeAtSite:)]) {
            [container p_syncPlayerScalingModeForCurrentSizeAtSite:@"kyotok_live"];
        }
    }
}

void KyoTokApplyLivePlaybackRate(void) {
    double target = [KyoTokSettings boolForKey:@"remember_speed"] ? [KyoTokSettings savedPlaybackRate] : 1.0;
    KyoTokLastUserSpeedSelectTime = CACurrentMediaTime();
    for (TTVideoEngine *engine in KyoTokWeakAll(KyoTokActiveVideoEngines())) {
        if ([engine respondsToSelector:@selector(setPlaybackSpeed:)]) {
            [engine setPlaybackSpeed:target];
        }
    }
}


#pragma mark - Download Hooks (No Watermark, Force Download, Anti-HDR Models)

@interface TikTokMusicDetailNewHeaderViewV2 : UIView
- (AWEMusicModel *)model;
- (AWEMusicModel *)audioModel;
@end

@interface TikTokMusicDetailHeaderSectionController : NSObject
- (UIView *)detailHeaderView;
@end

static const CGFloat KyoTokMusicDownloadRowHeight = 56.0;
static char KyoTokMusicDownloadHeaderKey;
static char KyoTokMusicConfiguringCellKey;

@interface KyoTokMusicDownloadHeader : UIView
@property (nonatomic, strong, readonly) TikTokMusicDetailNewHeaderViewV2 *nativeHeader;
@property (nonatomic, strong) KyoTokSpringButton *downloadButton;
@property (nonatomic, strong) NSLayoutConstraint *headerBottom;
- (instancetype)initWithHeader:(TikTokMusicDetailNewHeaderViewV2 *)header;
@end

@implementation KyoTokMusicDownloadHeader

- (instancetype)initWithHeader:(TikTokMusicDetailNewHeaderViewV2 *)header {
    self = [super initWithFrame:header.frame];
    if (!self) return nil;
    _nativeHeader = header;

    KyoTokSpringButton *button = [[KyoTokSpringButton alloc] initWithFrame:CGRectZero];
    button.pressedScale = 0.96;
    button.translatesAutoresizingMaskIntoConstraints = NO;
    button.layer.cornerRadius = 22.0;
    button.layer.cornerCurve = kCACornerCurveContinuous;
    button.clipsToBounds = YES;
    UIVisualEffect *effect = KyoTokFloatingGlassEffect(YES);
    if ([effect isKindOfClass:UIBlurEffect.class]) {
        effect = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial];
    }
    if (effect) {
        UIVisualEffectView *backdrop = [[UIVisualEffectView alloc] initWithEffect:effect];
        backdrop.userInteractionEnabled = NO;
        backdrop.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        backdrop.frame = button.bounds;
        [button insertSubview:backdrop atIndex:0];
    } else {
        button.backgroundColor = UIColor.secondarySystemBackgroundColor;
    }

    __weak TikTokMusicDetailNewHeaderViewV2 *weakHeader = header;
    [button addAction:[UIAction actionWithHandler:^(__unused UIAction *action) {
        TikTokMusicDetailNewHeaderViewV2 *currentHeader = weakHeader;
        KyoTokPresentMusicDownload([currentHeader model] ?: [currentHeader audioModel]);
    }] forControlEvents:UIControlEventTouchUpInside];
    self.downloadButton = button;
    [self addSubview:button];
    [NSLayoutConstraint activateConstraints:@[
        [button.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [button.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.leadingAnchor constant:16.0],
        [button.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-16.0],
        [button.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-6.0],
        [button.heightAnchor constraintEqualToConstant:44.0],
    ]];
    [self updateDownloadButton];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(downloadSettingsChanged:)
                                               name:KyoTokSettingsDidChangeNotification object:nil];
    return self;
}

- (void)willMoveToSuperview:(UIView *)newSuperview {
    if (newSuperview != self.superview) {
        [self.nativeHeader removeFromSuperview];
        self.headerBottom = nil;
    }
    [super willMoveToSuperview:newSuperview];
}

- (void)didMoveToSuperview {
    [super didMoveToSuperview];
    if (!self.superview || self.nativeHeader.superview == self) return;
    UIView *header = self.nativeHeader;
    header.translatesAutoresizingMaskIntoConstraints = NO;
    [self insertSubview:header belowSubview:self.downloadButton];
    self.headerBottom = [header.bottomAnchor constraintEqualToAnchor:self.bottomAnchor];
    [self updateDownloadButton];
    [NSLayoutConstraint activateConstraints:@[
        self.headerBottom,
        [header.topAnchor constraintEqualToAnchor:self.topAnchor],
        [header.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [header.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
    ]];
}

- (void)updateDownloadButton {
    BOOL enabled = [KyoTokSettings boolForKey:@"media_export"];
    self.headerBottom.constant = enabled ? -KyoTokMusicDownloadRowHeight : 0;
    self.downloadButton.hidden = !enabled;
    UIButtonConfiguration *configuration = [UIButtonConfiguration plainButtonConfiguration];
    configuration.title = KyoTokTr(@"Скачать");
    configuration.image = [UIImage systemImageNamed:@"arrow.down.to.line"];
    configuration.imagePadding = 7.0;
    configuration.contentInsets = NSDirectionalEdgeInsetsMake(0.0, 16.0, 0.0, 16.0);
    configuration.baseForegroundColor = UIColor.labelColor;
    self.downloadButton.configuration = configuration;
}

- (void)downloadSettingsChanged:(NSNotification *)notification {
    NSString *key = notification.userInfo[KyoTokChangedSettingKey];
    if (key && ![key isEqualToString:@"media_export"] && ![key isEqualToString:@"language"]) return;
    BOOL previousVisibility = !self.downloadButton.hidden;
    [self updateDownloadButton];
    if (previousVisibility == !self.downloadButton.hidden) return;
    for (UIView *view = self.superview; view; view = view.superview) {
        if (![view isKindOfClass:UICollectionView.class]) continue;
        [((UICollectionView *)view).collectionViewLayout invalidateLayout];
        break;
    }
}

@end

%group DownloadHooks

%hook TikTokMusicDetailHeaderSectionController

- (CGFloat)sectionHeight {
    CGFloat height = %orig;
    return height > 0.0 && [KyoTokSettings boolForKey:@"media_export"] ? height + KyoTokMusicDownloadRowHeight : height;
}

- (void)configCell:(UICollectionViewCell *)cell index:(NSInteger)index model:(id)model {
    objc_setAssociatedObject(self, &KyoTokMusicConfiguringCellKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    %orig;
    objc_setAssociatedObject(self, &KyoTokMusicConfiguringCellKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (UIView *)detailHeaderView {
    UIView *header = %orig;
    if (!objc_getAssociatedObject(self, &KyoTokMusicConfiguringCellKey)) return header;
    objc_setAssociatedObject(self, &KyoTokMusicConfiguringCellKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (![header isKindOfClass:objc_getClass("TikTokMusicDetailNewHeaderViewV2")]) return header;

    // The base header section pins this view to the cell's edges.
    KyoTokMusicDownloadHeader *container = objc_getAssociatedObject(self, &KyoTokMusicDownloadHeaderKey);
    if (container.nativeHeader != header) {
        [container removeFromSuperview];
        container = [[KyoTokMusicDownloadHeader alloc] initWithHeader:(TikTokMusicDetailNewHeaderViewV2 *)header];
        objc_setAssociatedObject(self, &KyoTokMusicDownloadHeaderKey, container, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return container;
}

%end

%hook AWEDownloadShareChannel

- (void)shareWithCompletion:(KyoTokDownloadShareCompletion)completion {
    if (!KyoTokInterceptDownloadShare(self, completion)) %orig(completion);
}

%end

%hook AWEDownloadPhotoAlbumShareChannel

- (void)shareWithCompletion:(KyoTokDownloadShareCompletion)completion {
    if (!KyoTokInterceptDownloadShare(self, completion)) %orig(completion);
}

%end

%hook AWEAwemeModel

- (BOOL)preventDownload {
    if ([KyoTokSettings boolForKey:@"force_download"]) {
        return NO;
    }
    return %orig;
}

- (BOOL)enableHDR {
    if ([KyoTokSettings boolForKey:@"anti_hdr"]) {
        return NO;
    }
    return %orig;
}

- (BOOL)isHDR {
    if ([KyoTokSettings boolForKey:@"anti_hdr"]) {
        return NO;
    }
    return %orig;
}

- (BOOL)isHDR:(BOOL)arg {
    if ([KyoTokSettings boolForKey:@"anti_hdr"]) {
        return NO;
    }
    return %orig(arg);
}

%end

%hook AWEVideoModel

- (id)HDRBitrateModels {
    if ([KyoTokSettings boolForKey:@"anti_hdr"]) {
        return nil;
    }
    return %orig;
}

%end

%hook AWEMediaDownloadConfigCommon

- (BOOL)isForbidDownload {
    if ([KyoTokSettings boolForKey:@"force_download"]) {
        return NO;
    }
    return %orig;
}

- (BOOL)needClientWaterMark {
    if ([KyoTokSettings boolForKey:@"no_watermark"]) {
        return NO;
    }
    return %orig;
}

- (BOOL)serverCaptionWatermark {
    if ([KyoTokSettings boolForKey:@"no_watermark"]) {
        return NO;
    }
    return %orig;
}

- (id)watermarkConfig {
    if ([KyoTokSettings boolForKey:@"no_watermark"]) {
        return nil;
    }
    return %orig;
}

- (id)downloadURL {
    if ([KyoTokSettings boolForKey:@"no_watermark"] &&
        [self respondsToSelector:@selector(p_clientOrNoWatermarkDownloadURL)]) {
        id cleanURL = [self p_clientOrNoWatermarkDownloadURL];
        if (cleanURL) {
            return cleanURL;
        }
    }
    return %orig;
}

- (id)liveDownloadURLFrom:(id)arg {
    if ([KyoTokSettings boolForKey:@"no_watermark"] &&
        [self respondsToSelector:@selector(p_liveNoWatermarkURLFrom:)]) {
        id cleanURL = [self p_liveNoWatermarkURLFrom:arg];
        if (cleanURL) {
            return cleanURL;
        }
    }
    return %orig(arg);
}

%end

%hook AWEMediaDownloadConfigDownload

- (BOOL)isForbidDownload {
    if ([KyoTokSettings boolForKey:@"force_download"]) {
        return NO;
    }
    return %orig;
}

%end

%hook AWEMediaDownloadOptions

- (BOOL)allowDownloadWithoutWatermark {
    if ([KyoTokSettings boolForKey:@"no_watermark"]) {
        return YES;
    }
    return %orig;
}

%end

%hook AWEMediaDownloadWatermarkStage

- (BOOL)shouldRun {
    if ([KyoTokSettings boolForKey:@"no_watermark"]) {
        return NO;
    }
    return %orig;
}

%end

%hook AWEMediaDownloadAwemeStage

- (BOOL)needAddPhotoAlbumWatermarkByMobile {
    if ([KyoTokSettings boolForKey:@"no_watermark"]) {
        return NO;
    }
    return %orig;
}

%end

%end

#pragma mark - Player Hooks (Remember Speed on Engine + Manager, Fast Mode)

%group PlayerHooks

%hook TTKPlaybackSpeedManager

- (BOOL)canMaintainSpeed {
    if ([KyoTokSettings boolForKey:@"remember_speed"]) {
        return YES;
    }
    return %orig;
}

- (void)resetMaintainedRate {
    if ([KyoTokSettings boolForKey:@"remember_speed"]) {
        return;
    }
    %orig;
}

- (void)recordRate:(double)rate {
    if (KyoTokHoldSpeedActive) {
        return;
    }
    if (rate >= 0.5 && rate <= 3.0) {
        KyoTokLastUserSpeedSelectTime = CACurrentMediaTime();
        [KyoTokSettings setSavedPlaybackRate:rate];
    }
    %orig(rate);
}

- (void)changeSpeedwithContext:(id)ctx model:(id)model speed:(double)speed enterMethod:(id)method {
    if (KyoTokHoldSpeedActive) {
        %orig(ctx, model, [KyoTokSettings holdPlaybackRate], method);
        return;
    }
    if (speed >= 0.5 && speed <= 3.0) {
        KyoTokLastUserSpeedSelectTime = CACurrentMediaTime();
        [KyoTokSettings setSavedPlaybackRate:speed];
    }
    %orig(ctx, model, speed, method);
}

- (void)changeSpeedwithContext:(id)ctx model:(id)model selectedIndex:(NSUInteger)idx enterMethod:(id)method {
    if ([self respondsToSelector:@selector(speedValues)]) {
        NSArray<NSNumber *> *vals = [self speedValues];
        if ([vals isKindOfClass:[NSArray class]] && idx < vals.count) {
            double speed = vals[idx].doubleValue;
            if (speed >= 0.5 && speed <= 3.0) {
                KyoTokLastUserSpeedSelectTime = CACurrentMediaTime();
                [KyoTokSettings setSavedPlaybackRate:speed];
            }
        }
    }
    %orig(ctx, model, idx, method);
}

- (double)maintainedRate {
    double orig = %orig;
    if ([KyoTokSettings boolForKey:@"remember_speed"]) {
        double saved = [KyoTokSettings savedPlaybackRate];
        if (saved >= 0.5 && saved <= 3.0) {
            return saved;
        }
    }
    return orig;
}

%end

%hook TTVideoEngine

- (void)play {
    KyoTokLastKnownPlaying = YES;
    KyoTokWeakAdd(KyoTokActiveVideoEngines(), self);
    if (KyoTokLaunchMuteActive && [self respondsToSelector:@selector(setMuted:)]) {
        [self setMuted:YES];
    }
    if ([KyoTokSettings boolForKey:@"background_play"] &&
        [self respondsToSelector:@selector(setIsEnableBackGroundPlay:)]) {
        [self setIsEnableBackGroundPlay:YES];
    }
    %orig;
    if (KyoTokHoldSpeedActive) {
        [self setPlaybackSpeed:[KyoTokSettings holdPlaybackRate]];
    } else if ([KyoTokSettings boolForKey:@"remember_speed"]) {
        double saved = [KyoTokSettings savedPlaybackRate];
        if (saved >= 0.5 && saved <= 3.0 && fabs(saved - 1.0) > 0.01) {
            [self setPlaybackSpeed:saved];
        }
    }
}

- (void)playVideo {
    KyoTokLastKnownPlaying = YES;
    KyoTokWeakAdd(KyoTokActiveVideoEngines(), self);
    if (KyoTokLaunchMuteActive && [self respondsToSelector:@selector(setMuted:)]) {
        [self setMuted:YES];
    }
    if ([KyoTokSettings boolForKey:@"background_play"] &&
        [self respondsToSelector:@selector(setIsEnableBackGroundPlay:)]) {
        [self setIsEnableBackGroundPlay:YES];
    }
    %orig;
    if (KyoTokHoldSpeedActive) {
        [self setPlaybackSpeed:[KyoTokSettings holdPlaybackRate]];
    } else if ([KyoTokSettings boolForKey:@"remember_speed"]) {
        double saved = [KyoTokSettings savedPlaybackRate];
        if (saved >= 0.5 && saved <= 3.0 && fabs(saved - 1.0) > 0.01) {
            [self setPlaybackSpeed:saved];
        }
    }
}

- (void)setMuted:(BOOL)muted {
    if (KyoTokLaunchMuteActive && !KyoTokSettingUnmuteNow && !muted) {
        %orig(YES);
        return;
    }
    %orig(muted);
}

- (BOOL)isEnableBackGroundPlay {
    if ([KyoTokSettings boolForKey:@"background_play"]) {
        return YES;
    }
    return %orig;
}

- (void)setIsEnableBackGroundPlay:(BOOL)enable {
    if ([KyoTokSettings boolForKey:@"background_play"]) {
        %orig(YES);
        return;
    }
    %orig(enable);
}

- (void)setScaleMode:(NSInteger)mode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        %orig(2);
        return;
    }
    %orig(mode);
}

- (void)setPlaybackSpeed:(double)speed {
    if (KyoTokHoldSpeedActive) {
        %orig([KyoTokSettings holdPlaybackRate]);
        return;
    }
    if ([KyoTokSettings boolForKey:@"remember_speed"]) {
        double saved = [KyoTokSettings savedPlaybackRate];
        BOOL recentExplicit = (CACurrentMediaTime() - KyoTokLastUserSpeedSelectTime) < 1.5;
        if (!recentExplicit && fabs(speed - 1.0) < 0.01 && saved >= 0.5 && saved <= 3.0 && fabs(saved - 1.0) > 0.01) {
            %orig(saved);
            return;
        }
    }
    %orig(speed);
}

- (void)pause {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig;
}

- (void)pause:(BOOL)async {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig(async);
}

- (void)pauseAsync {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig;
}

- (void)pauseVideo:(BOOL)arg {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig(arg);
}

%end

%hook AWEVideoPlayerController

- (void)play {
    if (KyoTokLaunchMuteActive && [self respondsToSelector:@selector(setMuted:)]) {
        [self setMuted:YES];
    }
    %orig;
    if (KyoTokHoldSpeedActive) {
        [self setPlaybackRate:(float)[KyoTokSettings holdPlaybackRate]];
    } else if ([KyoTokSettings boolForKey:@"remember_speed"]) {
        double saved = [KyoTokSettings savedPlaybackRate];
        if (saved >= 0.5 && saved <= 3.0 && fabs(saved - 1.0) > 0.01) {
            [self setPlaybackRate:(float)saved];
        }
    }
}

- (void)setMuted:(BOOL)muted {
    if (KyoTokLaunchMuteActive && !KyoTokSettingUnmuteNow && !muted) {
        %orig(YES);
        return;
    }
    %orig(muted);
}

- (void)setScalingMode:(NSInteger)mode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        %orig(2);
        return;
    }
    %orig(mode);
}

- (void)setPlaybackRate:(float)rate {
    if (KyoTokHoldSpeedActive) {
        %orig((float)[KyoTokSettings holdPlaybackRate]);
        return;
    }
    if ([KyoTokSettings boolForKey:@"remember_speed"]) {
        double saved = [KyoTokSettings savedPlaybackRate];
        BOOL recentExplicit = (CACurrentMediaTime() - KyoTokLastUserSpeedSelectTime) < 1.5;
        if (!recentExplicit && fabsf(rate - 1.0f) < 0.01f && saved >= 0.5 && saved <= 3.0 && fabs(saved - 1.0) > 0.01) {
            %orig((float)saved);
            return;
        }
    }
    %orig(rate);
}

%end

%hook AWEVideoPlayerView

- (void)setScalingMode:(NSInteger)mode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        %orig(2);
        return;
    }
    %orig(mode);
}

- (void)setPlayer:(id)player scaleMode:(NSInteger)mode rotateType:(NSInteger)rotateType {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        %orig(player, 2, rotateType);
        return;
    }
    %orig(player, mode, rotateType);
}

%end

%hook TTKMediaVideoPlayerController

- (BOOL)play {
    KyoTokLastKnownPlaying = YES;
    KyoTokWeakAdd(KyoTokActiveMediaControllers(), self);
    if (KyoTokLaunchMuteActive && [self respondsToSelector:@selector(setMuted:)]) {
        [self setMuted:YES];
    }
    return %orig;
}

- (void)setMuted:(BOOL)muted {
    if (KyoTokLaunchMuteActive && !KyoTokSettingUnmuteNow && !muted) {
        %orig(YES);
        return;
    }
    %orig(muted);
}

- (void)setPlaybackRate:(double)rate {
    if (KyoTokHoldSpeedActive) {
        %orig([KyoTokSettings holdPlaybackRate]);
        return;
    }
    %orig(rate);
}

- (void)changeToSpeed:(double)speed {
    if (KyoTokHoldSpeedActive) {
        %orig([KyoTokSettings holdPlaybackRate]);
        return;
    }
    %orig(speed);
}

- (BOOL)pause {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return NO;
    }
    if (!KyoTokAppIsBackgrounding) {
        KyoTokLastKnownPlaying = NO;
    }
    return %orig;
}

- (void)pauseWithMethod:(NSUInteger)method {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    if (!KyoTokAppIsBackgrounding) {
        KyoTokLastKnownPlaying = NO;
    }
    %orig(method);
}

- (NSInteger)scalingMode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return 2;
    }
    return %orig;
}

- (void)setScalingMode:(NSInteger)mode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        %orig(2);
        return;
    }
    %orig(mode);
}

%end

%hook TTKMediaPlayerRuntime

- (void)play {
    KyoTokWeakAdd(KyoTokActivePlayerRuntimes(), self);
    %orig;
}

- (void)pause {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig;
}

- (NSInteger)scalingMode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return 2;
    }
    return %orig;
}

- (void)setScalingMode:(NSInteger)mode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        %orig(2);
        return;
    }
    %orig(mode);
}

- (NSInteger)scaleMode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return 2;
    }
    return %orig;
}

- (void)setScaleMode:(NSInteger)mode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        %orig(2);
        return;
    }
    %orig(mode);
}

%end

%hook TTKMediaPlayerEngineComponent

- (void)play {
    KyoTokWeakAdd(KyoTokActiveEngineComponents(), self);
    %orig;
}

- (void)pause {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig;
}

- (NSInteger)scaleMode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return 2;
    }
    return %orig;
}

- (void)setScaleMode:(NSInteger)mode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        %orig(2);
        return;
    }
    %orig(mode);
}

%end

%hook TTKMainPlayer

- (void)play {
    KyoTokWeakAdd(KyoTokActiveMainPlayers(), self);
    if (KyoTokLaunchMuteActive && [self respondsToSelector:@selector(setMuted:)]) {
        [self setMuted:YES];
    }
    %orig;
}

- (void)setMuted:(BOOL)muted {
    if (KyoTokLaunchMuteActive && !KyoTokSettingUnmuteNow && !muted) {
        %orig(YES);
        return;
    }
    %orig(muted);
}

- (void)pause {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig;
}

- (NSInteger)playerViewScaleMode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return 2;
    }
    return %orig;
}

- (void)setPlayerViewScaleMode:(NSInteger)mode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        %orig(2);
        return;
    }
    %orig(mode);
}

%end

%hook TTKMainOwnPlayer

- (void)play {
    KyoTokLastKnownPlaying = YES;
    KyoTokWeakAdd(KyoTokActiveMainOwnPlayers(), self);
    if (KyoTokLaunchMuteActive && [self respondsToSelector:@selector(setMuted:)]) {
        [self setMuted:YES];
    }
    %orig;
}

- (void)setMuted:(BOOL)muted {
    if (KyoTokLaunchMuteActive && !KyoTokSettingUnmuteNow && !muted) {
        %orig(YES);
        return;
    }
    %orig(muted);
}

- (void)vod_setMuted:(BOOL)muted {
    if (KyoTokLaunchMuteActive && !KyoTokSettingUnmuteNow && !muted) {
        %orig(YES);
        return;
    }
    %orig(muted);
}

- (void)core_setMuted:(BOOL)muted {
    if (KyoTokLaunchMuteActive && !KyoTokSettingUnmuteNow && !muted) {
        %orig(YES);
        return;
    }
    %orig(muted);
}

- (void)setPlaybackSpeed:(double)speed {
    if (KyoTokHoldSpeedActive) {
        %orig([KyoTokSettings holdPlaybackRate]);
        return;
    }
    %orig(speed);
}

- (void)setSpeed:(float)speed {
    if (KyoTokHoldSpeedActive) {
        %orig((float)[KyoTokSettings holdPlaybackRate]);
        return;
    }
    %orig(speed);
}

- (void)pause {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig;
}

- (void)pause:(BOOL)arg {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig(arg);
}

- (NSInteger)scalingMode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return 2;
    }
    return %orig;
}

- (void)setScalingMode:(NSInteger)mode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        %orig(2);
        return;
    }
    %orig(mode);
}

%end

%hook IESOwnPlayerWrapper

- (void)play {
    KyoTokWeakAdd(KyoTokActiveOwnWrappers(), self);
    if (KyoTokLaunchMuteActive && [self respondsToSelector:@selector(setMute:)]) {
        [self setMute:YES];
    }
    %orig;
}

- (void)setMute:(BOOL)muted {
    if (KyoTokLaunchMuteActive && !KyoTokSettingUnmuteNow && !muted) {
        %orig(YES);
        return;
    }
    %orig(muted);
}

- (void)pause {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig;
}

- (NSInteger)scalingMode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return 2;
    }
    return %orig;
}

- (void)setScalingMode:(NSInteger)mode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        %orig(2);
        return;
    }
    %orig(mode);
}

%end

%hook TTKFeedVideoPlayConfig

+ (BOOL)playerStopWhenEnterBackground {
    if ([KyoTokSettings boolForKey:@"background_play"]) {
        return NO;
    }
    return %orig;
}

+ (double)playerStopWhenEnterBackgroundDelayTime {
    if ([KyoTokSettings boolForKey:@"background_play"]) {
        return 86400.0;
    }
    return %orig;
}

%end

%hook TTKMediaPlayControlService

- (BOOL)stop {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return NO;
    }
    return %orig;
}

- (BOOL)holdStop {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return NO;
    }
    return %orig;
}

- (void)realStopWithHold:(BOOL)hold {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig(hold);
}

- (void)_stop {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig;
}

- (BOOL)pause {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return NO;
    }
    if (!KyoTokAppIsBackgrounding) {
        KyoTokLastKnownPlaying = NO;
    }
    return %orig;
}

- (void)pauseWithMethod:(NSUInteger)method {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    if (!KyoTokAppIsBackgrounding) {
        KyoTokLastKnownPlaying = NO;
    }
    %orig(method);
}

%end

%hook TTKMediaStopFuncComponent

- (BOOL)stop {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return NO;
    }
    return %orig;
}

- (BOOL)holdStop {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return NO;
    }
    return %orig;
}

- (void)realStopWithHold:(BOOL)hold {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig(hold);
}

- (void)_stop {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig;
}

%end

%hook TTKMediaPauseFuncComponent

- (BOOL)pause {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return NO;
    }
    if (!KyoTokAppIsBackgrounding) {
        KyoTokLastKnownPlaying = NO;
    }
    return %orig;
}

- (void)pauseWithMethod:(NSUInteger)method {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    if (!KyoTokAppIsBackgrounding) {
        KyoTokLastKnownPlaying = NO;
    }
    %orig(method);
}

%end

%hook TTKAudioPanelService

- (BOOL)isBackgroundAudioSessionActive {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return YES;
    }
    return %orig;
}

%end

%hook TTAVPlayer2

+ (void)inActiveVoicePool {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig;
}

+ (void)audioUnitWillTerminal {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig;
}

%end

%hook TTKMediaPlayerViewController_legacy

- (void)setScaleMode:(NSInteger)mode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        %orig(2);
        return;
    }
    %orig(mode);
}

%end

%hook TTKFeedInteractionPlayerContainerElement

- (NSInteger)p_effectivePlayerScalingMode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return 2;
    }
    return %orig;
}

- (void)p_syncPlayerScalingModeForCurrentSizeAtSite:(id)site {
    KyoTokWeakAdd(KyoTokActivePlayerContainers(), self);
    %orig(site);
}

- (BOOL)p_shouldReserveSmallDeviceBottomSpaceForViewportSize:(CGSize)size {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return NO;
    }
    return %orig(size);
}

- (CGRect)p_playerContainerFrameByApplyingSmallDeviceBottomSpaceToBaseFrame:(CGRect)baseFrame
                                                                   hostView:(UIView *)hostView
                                                                      style:(NSUInteger *)style {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        if (style) *style = 0;
        return baseFrame;
    }
    return %orig(baseFrame, hostView, style);
}

- (CGAffineTransform)p_videoGeometryTransform {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return CGAffineTransformIdentity;
    }
    return %orig;
}

%end

%hook TTKFeedDynamicVideoLayoutHelper

+ (BOOL)applyLayoutWithModel:(id)model
                viewportSize:(CGSize)size
                   pageScene:(NSInteger)scene
                    pageType:(NSInteger)type
                 isLandscape:(BOOL)isLandscape
                      player:(id)player {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return NO;
    }
    return %orig(model, size, scene, type, isLandscape, player);
}

+ (BOOL)applyLayoutWithModel:(id)model
                viewportSize:(CGSize)size
                   pageScene:(NSInteger)scene
                    pageType:(NSInteger)type
                 isLandscape:(BOOL)isLandscape
                safeAreaLeft:(double)left
               safeAreaRight:(double)right
                      player:(id)player {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return NO;
    }
    return %orig(model, size, scene, type, isLandscape, left, right, player);
}

+ (BOOL)applyOuterFlowLayoutWithModel:(id)model
                         viewportSize:(CGSize)size
                            pageScene:(NSInteger)scene
                             pageType:(NSInteger)type
                               player:(id)player {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return NO;
    }
    return %orig(model, size, scene, type, player);
}

+ (void)applyEffectWithModel:(id)model player:(id)player {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return;
    }
    %orig(model, player);
}

%end

%hook TTKFeedPlayControlService

- (void)play {
    KyoTokLastKnownPlaying = YES;
    %orig;
}

- (void)pause {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    if (!KyoTokAppIsBackgrounding) {
        KyoTokLastKnownPlaying = NO;
    }
    %orig;
}

- (void)stop {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig;
}

- (void)holdStopPlayer {
    if ([KyoTokSettings boolForKey:@"background_play"] &&
        (KyoTokWasPlayingBeforeBackground || KyoTokLastKnownPlaying)) {
        KyoTokEnsureBackgroundAudioSession();
        return;
    }
    %orig;
}

- (void)holdStopPlayer:(BOOL)arg {
    if ([KyoTokSettings boolForKey:@"background_play"] &&
        (KyoTokWasPlayingBeforeBackground || KyoTokLastKnownPlaying)) {
        KyoTokEnsureBackgroundAudioSession();
        return;
    }
    %orig(arg);
}

%end

%hook TTKFeedDetailPlayControlService

- (void)play {
    KyoTokLastKnownPlaying = YES;
    %orig;
}

- (void)pause {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    if (!KyoTokAppIsBackgrounding) {
        KyoTokLastKnownPlaying = NO;
    }
    %orig;
}

- (void)pauseWithMethod:(NSUInteger)method {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    if (!KyoTokAppIsBackgrounding) {
        KyoTokLastKnownPlaying = NO;
    }
    %orig(method);
}

- (void)stop {
    if (KyoTokShouldIgnoreBackgroundPause()) {
        return;
    }
    %orig;
}

- (void)_appWillResignActive:(id)note {
    if ([KyoTokSettings boolForKey:@"background_play"] &&
        (KyoTokWasPlayingBeforeBackground || KyoTokLastKnownPlaying)) {
        KyoTokEnsureBackgroundAudioSession();
        return;
    }
    %orig(note);
}

- (void)_appDidEnterBackground:(id)note {
    if ([KyoTokSettings boolForKey:@"background_play"] &&
        (KyoTokWasPlayingBeforeBackground || KyoTokLastKnownPlaying)) {
        KyoTokEnsureBackgroundAudioSession();
        return;
    }
    %orig(note);
}

- (void)_windowDidResignKeyNotification:(id)note {
    if ([KyoTokSettings boolForKey:@"background_play"] &&
        (KyoTokWasPlayingBeforeBackground || KyoTokLastKnownPlaying)) {
        return;
    }
    %orig(note);
}

%end

%hook TTKFeedPlayerResourceReleaseComponent

- (void)holdStopPlayer {
    if ([KyoTokSettings boolForKey:@"background_play"] &&
        (KyoTokWasPlayingBeforeBackground || KyoTokLastKnownPlaying)) {
        KyoTokEnsureBackgroundAudioSession();
        return;
    }
    %orig;
}

%end

%hook TTKFeedLiveTabCollectionViewController

- (void)holdStopPlayer {
    if ([KyoTokSettings boolForKey:@"background_play"] &&
        (KyoTokWasPlayingBeforeBackground || KyoTokLastKnownPlaying)) {
        KyoTokEnsureBackgroundAudioSession();
        return;
    }
    %orig;
}

%end

%hook TTKFeedLiveTabPlayControlService

- (void)applicationDidEnterBackground:(id)note {
    if ([KyoTokSettings boolForKey:@"background_play"] &&
        (KyoTokWasPlayingBeforeBackground || KyoTokLastKnownPlaying)) {
        KyoTokEnsureBackgroundAudioSession();
        return;
    }
    %orig(note);
}

%end

%hook TTVideoEngineSYSAVPlayer

- (void)appWillResignActive:(id)note {
    if ([KyoTokSettings boolForKey:@"background_play"] &&
        (KyoTokWasPlayingBeforeBackground || KyoTokLastKnownPlaying)) {
        KyoTokEnsureBackgroundAudioSession();
        return;
    }
    %orig(note);
}

- (void)appDidEnterBackground:(id)note {
    if ([KyoTokSettings boolForKey:@"background_play"] &&
        (KyoTokWasPlayingBeforeBackground || KyoTokLastKnownPlaying)) {
        KyoTokEnsureBackgroundAudioSession();
        return;
    }
    %orig(note);
}

%end

%hook TTKMediaMusicComponent

- (void)willEnterBackground:(id)note {
    if ([KyoTokSettings boolForKey:@"background_play"] &&
        (KyoTokWasPlayingBeforeBackground || KyoTokLastKnownPlaying)) {
        return;
    }
    %orig(note);
}

- (void)disableBackgroundAudioIfNeeded {
    if ([KyoTokSettings boolForKey:@"background_play"] &&
        (KyoTokWasPlayingBeforeBackground || KyoTokLastKnownPlaying)) {
        return;
    }
    %orig;
}

- (BOOL)isBackgroundAudioEnabled {
    if ([KyoTokSettings boolForKey:@"background_play"]) {
        return YES;
    }
    return %orig;
}

- (void)setBackgroundAudioEnabled:(BOOL)enabled {
    if ([KyoTokSettings boolForKey:@"background_play"]) {
        %orig(YES);
        return;
    }
    %orig(enabled);
}

%end

%hook TTKFeedPlayerPlayDefaultInterceptor

- (NSInteger)videoContentMode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return 2;
    }
    return %orig;
}

- (NSInteger)coverContentMode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return 2;
    }
    return %orig;
}

%end

%hook TTKFWTFPlayerScaleInterceptor

- (NSInteger)videoContentMode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return 2;
    }
    return %orig;
}

- (NSInteger)coverContentMode {
    if ([KyoTokSettings boolForKey:@"fill_screen"]) {
        return 2;
    }
    return %orig;
}

%end

%hook TTKFeedTableViewService

- (void)setTableViewAnimationDuration:(double)duration {
    if ([KyoTokSettings boolForKey:@"fast_mode"] && duration > 0.16) {
        %orig(0.16);
        return;
    }
    %orig(duration);
}

%end

%hook TTKFeedInteractionLongPressSpeedUpManager

- (void)startFastPlayBack {
    BOOL enabled = [KyoTokSettings boolForKey:@"hold_speed_enabled"];
    KyoTokNativeLongPressSpeedActive = enabled;
    if (enabled) KyoTokCapturePreHoldRate();
    %orig;
    if (enabled) KyoTokApplyHoldSpeed(YES);
}

- (void)startFastPlayBack:(BOOL)arg {
    BOOL enabled = [KyoTokSettings boolForKey:@"hold_speed_enabled"];
    KyoTokNativeLongPressSpeedActive = enabled;
    if (enabled) KyoTokCapturePreHoldRate();
    %orig(arg);
    if (enabled) KyoTokApplyHoldSpeed(YES);
}

- (void)stopFastPlayBack {
    KyoTokNativeLongPressSpeedActive = NO;
    %orig;
    if (KyoTokHoldSpeedActive) {
        KyoTokApplyHoldSpeed(NO);
    }
}

- (void)stopFastPlayBack:(BOOL)arg {
    KyoTokNativeLongPressSpeedActive = NO;
    %orig(arg);
    if (KyoTokHoldSpeedActive) {
        KyoTokApplyHoldSpeed(NO);
    }
}

- (void)iPadStopFastPlayBackWithExpectedPlaybackRate:(double)rate {
    %orig(KyoTokHoldSpeedActive ? KyoTokPreHoldPlaybackRate : rate);
    KyoTokCancelHoldSpeed();
}

- (void)stopFastPlayBack:(BOOL)arg expectedPlaybackRate:(double)rate {
    KyoTokNativeLongPressSpeedActive = NO;
    if (KyoTokHoldSpeedActive) {
        double restore = [KyoTokSettings boolForKey:@"remember_speed"]
            ? [KyoTokSettings savedPlaybackRate]
            : KyoTokPreHoldPlaybackRate;
        %orig(arg, (restore >= 0.5 && restore <= 3.0) ? restore : rate);
        KyoTokApplyHoldSpeed(NO);
        return;
    }
    %orig(arg, rate);
}

%end

%hook TTKPortraitLongPressSpeedUpPlugin

- (void)startLongPressSpeedup {
    BOOL enabled = [KyoTokSettings boolForKey:@"hold_speed_enabled"];
    KyoTokNativeLongPressSpeedActive = enabled;
    if (enabled) KyoTokCapturePreHoldRate();
    %orig;
    if (enabled) KyoTokApplyHoldSpeed(YES);
}

- (void)endLongPressSpeedup {
    KyoTokNativeLongPressSpeedActive = NO;
    %orig;
    if (KyoTokHoldSpeedActive) {
        KyoTokApplyHoldSpeed(NO);
    }
}

%end

%end



void KyoTokInitPlayerHooks(void) {
    %init(DownloadHooks);
    %init(PlayerHooks);

    if ([KyoTokSettings boolForKey:@"mute_on_launch"]) {
        KyoTokLaunchMuteActive = YES;
        dispatch_async(dispatch_get_main_queue(), ^{
            AVAudioSession *session = [AVAudioSession sharedInstance];
            if (!KyoTokSharedVolumeObserver) {
                KyoTokSharedVolumeObserver = [KyoTokVolumeObserver new];
                KyoTokSharedVolumeObserver.initialVolume = session.outputVolume;
                [session addObserver:KyoTokSharedVolumeObserver
                          forKeyPath:@"outputVolume"
                             options:NSKeyValueObservingOptionNew
                             context:NULL];
            }
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                if (KyoTokLaunchMuteActive) {
                    [KyoTokGlassPanel setLaunchMutePillVisible:YES];
                }
            });
        });
    }
}
