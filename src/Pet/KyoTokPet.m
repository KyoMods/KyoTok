#import "KyoTokPet.h"
#import "KyoTokPetSprites.h"
#import "KyoTokSettings.h"
#import <QuartzCore/QuartzCore.h>
#import <math.h>
#import <stdlib.h>

static inline CGFloat KyoTokPetRand(void) {
    return (CGFloat)arc4random() / (CGFloat)UINT32_MAX;
}

#pragma mark - Preview view (for picker card)

@interface KyoTokPetPreviewView ()
@property (nonatomic, copy) NSString *petID;
@property (nonatomic, strong) CALayer *spriteLayer;
@end

@implementation KyoTokPetPreviewView

- (instancetype)initWithPetID:(NSString *)petID {
    self = [super initWithFrame:CGRectMake(0.0, 0.0, 32.0, 32.0)];
    if (!self) return nil;
    _petID = [petID copy];
    self.userInteractionEnabled = NO;
    _spriteLayer = [CALayer layer];
    _spriteLayer.magnificationFilter = kCAFilterNearest;
    _spriteLayer.minificationFilter = kCAFilterNearest;
    _spriteLayer.contentsGravity = kCAGravityResizeAspect;
    [self.layer addSublayer:_spriteLayer];
    [self refreshAccent];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.spriteLayer.frame = self.bounds;
    [CATransaction commit];
}

- (void)setPetID:(NSString *)petID {
    _petID = [petID copy];
    [self refreshAccent];
}

- (void)refreshAccent {
    NSArray<UIImage *> *frames = KyoTokFramesForPet(self.petID);
    if (frames.count > 0) {
        self.spriteLayer.contents = (__bridge id)frames[0].CGImage;
    }
}

@end

#pragma mark - Interactive pixel pet view

@interface KyoTokPetDisplayLinkProxy : NSObject
@property (nonatomic, weak) id target;
@property (nonatomic, assign) SEL action;
@end

@implementation KyoTokPetDisplayLinkProxy
- (void)tick:(CADisplayLink *)link {
    id tgt = self.target;
    if (!tgt || !self.action) {
        [link invalidate];
        return;
    }
    ((void (*)(id, SEL, CADisplayLink *))[tgt methodForSelector:self.action])(tgt, self.action, link);
}
@end

@interface KyoTokPetView ()
@property (nonatomic, assign, readwrite) KyoTokPetMode mode;
@property (nonatomic, strong) CALayer *shadowLayer;
@property (nonatomic, strong) CALayer *spriteLayer;
@property (nonatomic, strong) NSArray<UIImage *> *frames;
@property (nonatomic, strong) NSTimer *animTimer;
@property (nonatomic, strong) CADisplayLink *fallLink;
@property (nonatomic, assign) CFTimeInterval lastFallTimestamp;
@property (nonatomic, assign) BOOL isFalling;
@property (nonatomic, assign) CGFloat velocityX;
@property (nonatomic, assign) CGFloat velocityY;
@property (nonatomic, assign) BOOL running;
@property (nonatomic, assign) BOOL appInBackground;
@property (nonatomic, assign) KyoTokPetState state;
@property (nonatomic, assign) BOOL facingRight;
@property (nonatomic, assign) CGFloat walkSpeed;
@property (nonatomic, assign) NSInteger tickCount;
@property (nonatomic, assign) CFTimeInterval stateUntil;
@property (nonatomic, assign) CFTimeInterval lastInteractionTime;
@property (nonatomic, assign) CFTimeInterval lastSwipeReactTime;
@property (nonatomic, assign) CFTimeInterval nextBlinkTime;
@property (nonatomic, assign) CFTimeInterval nextZzzTime;
@property (nonatomic, assign) CFTimeInterval blinkUntil;
@property (nonatomic, assign) BOOL positionInitialized;
@property (nonatomic, assign) CGPoint dragStartCenter;
@property (nonatomic, assign) BOOL isDragging;
@property (nonatomic, assign) CFTimeInterval happyStartTime;
@property (nonatomic, assign) CFTimeInterval happyDuration;
@property (nonatomic, assign) NSInteger happyBounces;
@end

@implementation KyoTokPetView

- (instancetype)initWithMode:(KyoTokPetMode)mode {
    CGFloat spriteSize = (mode == KyoTokPetModeBanner) ? 32.0 : 48.0;
    self = [super initWithFrame:CGRectMake(0.0, 0.0, spriteSize, spriteSize)];
    if (!self) return nil;
    _mode = mode;
    _facingRight = YES;
    _state = KyoTokPetStateIdle;
    _walkSpeed = (mode == KyoTokPetModeBanner) ? 24.0 : 30.0;
    _lastInteractionTime = CACurrentMediaTime();
    _stateUntil = _lastInteractionTime + 1.8;
    _nextBlinkTime = _lastInteractionTime + 2.4 + KyoTokPetRand() * 2.2;
    _nextZzzTime = 0.0;

    self.backgroundColor = [UIColor clearColor];
    self.clipsToBounds = NO;
    self.userInteractionEnabled = (mode == KyoTokPetModeOverlay);

    _shadowLayer = [CALayer layer];
    _shadowLayer.backgroundColor = [UIColor colorWithWhite:0.0 alpha:(mode == KyoTokPetModeBanner ? 0.16 : 0.28)].CGColor;
    [self.layer addSublayer:_shadowLayer];

    _spriteLayer = [CALayer layer];
    _spriteLayer.magnificationFilter = kCAFilterNearest;
    _spriteLayer.minificationFilter = kCAFilterNearest;
    _spriteLayer.contentsGravity = kCAGravityResizeAspect;
    [self.layer addSublayer:_spriteLayer];

    [self layoutSpriteLayers];
    [self refreshAppearance];

    if (mode == KyoTokPetModeOverlay) {
        UITapGestureRecognizer *doubleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleDoubleTap)];
        doubleTap.numberOfTapsRequired = 2;
        [self addGestureRecognizer:doubleTap];

        UITapGestureRecognizer *singleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleSingleTap)];
        singleTap.numberOfTapsRequired = 1;
        [singleTap requireGestureRecognizerToFail:doubleTap];
        [self addGestureRecognizer:singleTap];

        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleDrag:)];
        pan.maximumNumberOfTouches = 1;
        [self addGestureRecognizer:pan];
    }

    NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
    [nc addObserver:self selector:@selector(handleSettingsChanged:) name:KyoTokSettingsDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(handlePetEvent:) name:KyoTokPetEventNotification object:nil];
    [nc addObserver:self selector:@selector(handleEnterBackground) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [nc addObserver:self selector:@selector(handleEnterForeground) name:UIApplicationWillEnterForegroundNotification object:nil];
    [nc addObserver:self selector:@selector(handleEnterBackground) name:UISceneDidEnterBackgroundNotification object:nil];
    [nc addObserver:self selector:@selector(handleEnterForeground) name:UISceneWillEnterForegroundNotification object:nil];
    return self;
}

- (void)dealloc {
    [self.animTimer invalidate];
    [self.fallLink invalidate];
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

- (CGFloat)preferredSpriteSize {
    BOOL isBoykisser = [[KyoTokSettings selectedPetID] isEqualToString:@"boykisser"];
    if (self.mode == KyoTokPetModeBanner) {
        return isBoykisser ? 32.0 : 32.0;
    }
    return isBoykisser ? 46.0 : 48.0;
}

- (void)updateBoundsKeepingBottomCenter {
    CGFloat targetSize = [self preferredSpriteSize];
    if (fabs(self.bounds.size.width - targetSize) < 0.5 &&
        fabs(self.bounds.size.height - targetSize) < 0.5) {
        return;
    }
    CGPoint oldCenter = self.center;
    CGFloat oldBottom = oldCenter.y + self.bounds.size.height * 0.5;
    self.bounds = CGRectMake(0.0, 0.0, targetSize, targetSize);
    if (self.positionInitialized) {
        self.center = CGPointMake(oldCenter.x, oldBottom - targetSize * 0.5);
    }
    [self layoutSpriteLayers];
}

- (void)layoutSpriteLayers {
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGFloat shadowW = w * 0.62;
    CGFloat shadowH = (self.mode == KyoTokPetModeBanner) ? 4.0 : 6.0;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.shadowLayer.frame = CGRectMake((w - shadowW) * 0.5, h - shadowH * 0.72, shadowW, shadowH);
    self.shadowLayer.cornerRadius = shadowH * 0.5;
    self.spriteLayer.frame = self.bounds;
    [CATransaction commit];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [self layoutSpriteLayers];
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (self.hidden || self.alpha < 0.05 || !self.userInteractionEnabled) {
        return nil;
    }
    CGRect hitBounds = CGRectInset(self.bounds, -6.0, -6.0);
    return CGRectContainsPoint(hitBounds, point) ? self : nil;
}

- (void)didMoveToSuperview {
    [super didMoveToSuperview];
    if (self.superview && !self.positionInitialized) {
        [self placeInitialPosition];
    }
}

- (void)placeInitialPosition {
    UIView *parent = self.superview;
    if (!parent || CGRectIsEmpty(parent.bounds)) return;
    self.positionInitialized = YES;

    CGFloat halfW = self.bounds.size.width * 0.5;
    CGFloat halfH = self.bounds.size.height * 0.5;
    if (self.mode == KyoTokPetModeBanner) {
        CGFloat startX = MAX(halfW + 16.0, parent.bounds.size.width * 0.72);
        CGFloat floorY = self.surfaceYAtX ? self.surfaceYAtX(startX) : (parent.bounds.size.height - 6.0);
        self.center = CGPointMake(startX, floorY - halfH + 3.0);
        self.facingRight = NO;
        [self applyFacingTransform];
    } else {
        UIEdgeInsets safe = parent.safeAreaInsets;
        CGFloat minX = safe.left + halfW + 10.0;
        CGFloat maxX = parent.bounds.size.width - safe.right - halfW - 10.0;
        CGFloat minY = safe.top + halfH + 54.0;
        CGFloat maxY = parent.bounds.size.height - safe.bottom - halfH - 58.0;
        if (maxX < minX) maxX = minX;
        if (maxY < minY) maxY = minY;

        CGFloat cx = minX + (maxX - minX) * 0.24;
        CGFloat cy = maxY;
        if ([KyoTokSettings hasSavedPetPosition]) {
            double fx = 0.24;
            double fy = 1.0;
            [KyoTokSettings getSavedPetPositionX:&fx y:&fy];
            cx = minX + (maxX - minX) * (CGFloat)fx;
            cy = minY + (maxY - minY) * (CGFloat)fy;
        }
        self.center = CGPointMake(cx, cy);
    }
}

- (void)clampToSuperviewAnimated:(BOOL)animated {
    UIView *parent = self.superview;
    if (!parent || CGRectIsEmpty(parent.bounds)) return;
    if (!self.positionInitialized) {
        [self placeInitialPosition];
        return;
    }

    CGFloat halfW = self.bounds.size.width * 0.5;
    CGFloat halfH = self.bounds.size.height * 0.5;
    CGPoint c = self.center;
    if (self.mode == KyoTokPetModeBanner) {
        CGFloat minX = halfW + 10.0;
        CGFloat maxX = MAX(minX, parent.bounds.size.width - halfW - 10.0);
        c.x = fmin(fmax(c.x, minX), maxX);
        CGFloat floorY = self.surfaceYAtX ? self.surfaceYAtX(c.x) : (parent.bounds.size.height - 6.0);
        c.y = floorY - halfH + 3.0;
    } else {
        UIEdgeInsets safe = parent.safeAreaInsets;
        CGFloat minX = safe.left + halfW + 10.0;
        CGFloat maxX = MAX(minX, parent.bounds.size.width - safe.right - halfW - 10.0);
        CGFloat minY = safe.top + halfH + 54.0;
        CGFloat maxY = MAX(minY, parent.bounds.size.height - safe.bottom - halfH - 58.0);
        c.x = fmin(fmax(c.x, minX), maxX);
        c.y = fmin(fmax(c.y, minY), maxY);
    }

    if (animated) {
        [UIView animateWithDuration:0.20 delay:0.0 options:UIViewAnimationOptionCurveEaseOut animations:^{
            self.center = c;
        } completion:nil];
    } else {
        self.center = c;
    }
}

- (void)saveNormalizedOverlayPosition {
    if (self.mode != KyoTokPetModeOverlay) return;
    UIView *parent = self.superview;
    if (!parent || CGRectIsEmpty(parent.bounds)) return;
    UIEdgeInsets safe = parent.safeAreaInsets;
    CGFloat halfW = self.bounds.size.width * 0.5;
    CGFloat halfH = self.bounds.size.height * 0.5;
    CGFloat minX = safe.left + halfW + 10.0;
    CGFloat maxX = MAX(minX, parent.bounds.size.width - safe.right - halfW - 10.0);
    CGFloat minY = safe.top + halfH + 54.0;
    CGFloat maxY = MAX(minY, parent.bounds.size.height - safe.bottom - halfH - 58.0);
    double fx = (maxX > minX) ? ((self.center.x - minX) / (maxX - minX)) : 0.24;
    double fy = (maxY > minY) ? ((self.center.y - minY) / (maxY - minY)) : 1.0;
    [KyoTokSettings setSavedPetPositionX:fx y:fy];
}

- (void)refreshAppearance {
    [self updateBoundsKeepingBottomCenter];
    self.frames = KyoTokFramesForPet([KyoTokSettings selectedPetID]);
    BOOL enabled = [KyoTokSettings boolForKey:@"pet_enabled"];
    self.hidden = !enabled;
    if (self.positionInitialized) {
        [self clampToSuperviewAnimated:NO];
    }
    [self updateSpriteFrameForNow:CACurrentMediaTime()];
    [self updateTimerState];
}

- (void)stopFalling {
    self.isFalling = NO;
    self.velocityX = 0.0;
    self.velocityY = 0.0;
    self.lastFallTimestamp = 0.0;
    if (self.fallLink) {
        [self.fallLink invalidate];
        self.fallLink = nil;
    }
}

- (void)startFallingWithVelocityX:(CGFloat)vx velocityY:(CGFloat)vy {
    if (self.mode != KyoTokPetModeOverlay) return;
    if (![KyoTokSettings boolForKey:@"pet_gravity"] || ![KyoTokSettings boolForKey:@"pet_enabled"]) return;
    if (self.appInBackground || !self.superview) return;

    UIView *parent = self.superview;
    UIEdgeInsets safe = parent.safeAreaInsets;
    CGFloat halfH = self.bounds.size.height * 0.5;
    CGFloat minY = safe.top + halfH + 54.0;
    CGFloat maxY = MAX(minY, parent.bounds.size.height - safe.bottom - halfH - 58.0);
    if (self.center.y >= maxY - 1.0 && vy >= 0.0) {
        return;
    }

    self.isFalling = YES;
    self.velocityX = fmin(fmax(vx, -520.0), 520.0);
    self.velocityY = fmin(fmax(vy, -420.0), 650.0);
    self.lastFallTimestamp = 0.0;
    if (!self.fallLink) {
        KyoTokPetDisplayLinkProxy *proxy = [KyoTokPetDisplayLinkProxy new];
        proxy.target = self;
        proxy.action = @selector(stepFallWithDisplayLink:);
        self.fallLink = [CADisplayLink displayLinkWithTarget:proxy selector:@selector(tick:)];
        self.fallLink.preferredFrameRateRange = CAFrameRateRangeMake(60, 120, 120);
        [self.fallLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    }
}

- (void)stepFallWithDisplayLink:(CADisplayLink *)link {
    UIView *parent = self.superview;
    if (!parent || self.isDragging || self.appInBackground ||
        !self.running || ![KyoTokSettings boolForKey:@"pet_gravity"] ||
        ![KyoTokSettings boolForKey:@"pet_enabled"]) {
        [self stopFalling];
        return;
    }

    CFTimeInterval ts = link.timestamp;
    CGFloat dt = (self.lastFallTimestamp > 0.0) ? (CGFloat)(ts - self.lastFallTimestamp) : (1.0 / 60.0);
    self.lastFallTimestamp = ts;
    dt = fmin(fmax(dt, 0.001), 0.033);

    UIEdgeInsets safe = parent.safeAreaInsets;
    CGFloat halfW = self.bounds.size.width * 0.5;
    CGFloat halfH = self.bounds.size.height * 0.5;
    CGFloat minX = safe.left + halfW + 10.0;
    CGFloat maxX = MAX(minX, parent.bounds.size.width - safe.right - halfW - 10.0);
    CGFloat minY = safe.top + halfH + 46.0;
    CGFloat maxY = MAX(minY, parent.bounds.size.height - safe.bottom - halfH - 58.0);

    const CGFloat gravity = 1480.0;
    self.velocityY += gravity * dt;
    CGFloat nx = self.center.x + self.velocityX * dt;
    CGFloat ny = self.center.y + self.velocityY * dt;

    if (nx <= minX) {
        nx = minX;
        self.velocityX = fabs(self.velocityX) * 0.45;
        self.facingRight = YES;
        [self applyFacingTransform];
    } else if (nx >= maxX) {
        nx = maxX;
        self.velocityX = -fabs(self.velocityX) * 0.45;
        self.facingRight = NO;
        [self applyFacingTransform];
    }

    if (ny < minY) {
        ny = minY;
        if (self.velocityY < 0.0) self.velocityY = -self.velocityY * 0.25;
    }

    if (ny >= maxY) {
        ny = maxY;
        CGFloat impact = fabs(self.velocityY);
        self.center = CGPointMake(nx, ny);
        if (impact > 110.0) {
            self.velocityY = -impact * 0.34;
            self.velocityX *= 0.72;
            [self performSquashBounceWithIntensity:fmin(impact / 620.0, 1.0)];
            UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleSoft];
            [haptic impactOccurredWithIntensity:fmin(0.25 + impact / 950.0, 0.75)];
        } else {
            [self stopFalling];
            self.state = KyoTokPetStateIdle;
            self.stateUntil = CACurrentMediaTime() + 1.8;
            [self saveNormalizedOverlayPosition];
            [self updateSpriteFrameForNow:CACurrentMediaTime()];
        }
        return;
    }

    self.center = CGPointMake(nx, ny);
    if (self.velocityY > 180.0 && self.state != KyoTokPetStateDrag) {
        self.state = KyoTokPetStateDrag;
        [self updateSpriteFrameForNow:CACurrentMediaTime()];
    }
}

- (void)performSquashBounceWithIntensity:(CGFloat)intensity {
    CGFloat sx = 1.0 + 0.20 * intensity;
    CGFloat sy = 1.0 - 0.18 * intensity;
    [UIView animateWithDuration:0.06 animations:^{
        self.transform = CGAffineTransformMakeScale(sx, sy);
    } completion:^(BOOL finished) {
        [UIView animateWithDuration:0.20 delay:0.0 usingSpringWithDamping:0.55 initialSpringVelocity:0.8 options:0 animations:^{
            self.transform = CGAffineTransformIdentity;
        } completion:nil];
    }];
}

- (void)setRunning:(BOOL)running {
    _running = running;
    if (running && self.superview && !self.positionInitialized) {
        [self placeInitialPosition];
    }
    [self updateTimerState];
}

- (void)updateTimerState {
    BOOL enabled = [KyoTokSettings boolForKey:@"pet_enabled"];
    BOOL shouldTick = self.running && enabled && !self.appInBackground && self.superview != nil;
    if (shouldTick && !self.animTimer) {
        __weak typeof(self) weakSelf = self;
        self.animTimer = [NSTimer scheduledTimerWithTimeInterval:KYOTOK_PET_TICK_INTERVAL
                                                         repeats:YES
                                                           block:^(NSTimer *timer) {
            KyoTokPetView *strongSelf = weakSelf;
            if (!strongSelf) {
                [timer invalidate];
                return;
            }
            [strongSelf stepSimulation];
        }];
        [NSRunLoop.mainRunLoop addTimer:self.animTimer forMode:NSRunLoopCommonModes];
    } else if (!shouldTick && self.animTimer) {
        [self.animTimer invalidate];
        self.animTimer = nil;
    }
    if (!shouldTick) {
        [self stopFalling];
    }
}

- (void)handleSettingsChanged:(NSNotification *)note {
    NSString *changed = note.userInfo[KyoTokChangedSettingKey];
    if ([changed isEqualToString:@"pet_enabled"] ||
        [changed isEqualToString:@"pet_id"] ||
        [changed isEqualToString:@"accent_color"] ||
        [changed isEqualToString:@"pet_gravity"] ||
        [changed isEqualToString:@"__reset__"]) {
        [self refreshAppearance];
        if ([changed isEqualToString:@"pet_id"]) {
            [self enterHappyWithBounces:1 hearts:NO];
        } else if ([changed isEqualToString:@"pet_gravity"]) {
            if ([KyoTokSettings boolForKey:@"pet_gravity"]) {
                [self startFallingWithVelocityX:0.0 velocityY:0.0];
            } else {
                [self stopFalling];
            }
        } else if ([changed isEqualToString:@"__reset__"]) {
            [self stopFalling];
            self.positionInitialized = NO;
            [self placeInitialPosition];
        }
    }
}

- (void)handlePetEvent:(NSNotification *)note {
    if (![KyoTokSettings boolForKey:@"pet_enabled"]) return;
    if (!self.running || self.appInBackground) return;
    NSString *event = note.userInfo[KyoTokPetEventKey];
    CFTimeInterval now = CACurrentMediaTime();

    if ([event isEqualToString:@"like"]) {
        self.lastInteractionTime = now;
        [self enterHappyWithBounces:1 hearts:YES];
    } else if ([event isEqualToString:@"follow"]) {
        self.lastInteractionTime = now;
        [self enterHappyWithBounces:2 hearts:NO];
        [self spawnParticles:KyoTokSparkleImage() count:3 size:10.0 spread:18.0];
    } else if ([event isEqualToString:@"swipe"]) {
        if (now - self.lastSwipeReactTime < 1.8) return;
        self.lastSwipeReactTime = now;
        self.lastInteractionTime = now;
        if (self.state == KyoTokPetStateSleep) {
            self.state = KyoTokPetStateIdle;
            self.stateUntil = now + 2.0;
        } else if (self.state != KyoTokPetStateDrag && self.state != KyoTokPetStateHappy) {
            if (KyoTokPetRand() < 0.45) {
                self.facingRight = (KyoTokPetRand() < 0.5);
                [self applyFacingTransform];
                self.state = KyoTokPetStateWalk;
                self.stateUntil = now + 1.4 + KyoTokPetRand() * 1.4;
            }
            [self performLittleHop];
        }
    }
}

- (void)handleEnterBackground {
    self.appInBackground = YES;
    [self updateTimerState];
}

- (void)handleEnterForeground {
    self.appInBackground = NO;
    [self updateTimerState];
}

#pragma mark - Gestures

- (void)handleSingleTap {
    if (![KyoTokSettings boolForKey:@"pet_enabled"]) return;
    self.lastInteractionTime = CACurrentMediaTime();
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleSoft];
    [haptic impactOccurredWithIntensity:0.65];
    [self enterHappyWithBounces:1 hearts:YES];
}

- (void)handleDoubleTap {
    if (![KyoTokSettings boolForKey:@"pet_enabled"]) return;
    CFTimeInterval now = CACurrentMediaTime();
    self.lastInteractionTime = now;
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [haptic impactOccurred];

    if (self.state == KyoTokPetStateSleep) {
        self.state = KyoTokPetStateIdle;
        self.stateUntil = now + 2.5;
        [self performLittleHop];
        [self spawnParticles:KyoTokSparkleImage() count:2 size:9.0 spread:14.0];
    } else {
        self.state = KyoTokPetStateSleep;
        self.stateUntil = now + 3600.0;
        self.nextZzzTime = now + 0.35;
        [self updateSpriteFrameForNow:now];
    }
}

- (void)handleDrag:(UIPanGestureRecognizer *)pan {
    UIView *parent = self.superview;
    if (!parent) return;
    CFTimeInterval now = CACurrentMediaTime();
    self.lastInteractionTime = now;

    if (pan.state == UIGestureRecognizerStateBegan) {
        [self stopFalling];
        self.isDragging = YES;
        self.dragStartCenter = self.center;
        self.state = KyoTokPetStateDrag;
        UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
        [haptic impactOccurred];
        [UIView animateWithDuration:0.12 animations:^{
            self.transform = CGAffineTransformMakeScale(1.08, 1.08);
            self.shadowLayer.opacity = 0.25f;
        }];
        [self updateSpriteFrameForNow:now];
    } else if (pan.state == UIGestureRecognizerStateChanged) {
        CGPoint t = [pan translationInView:parent];
        CGFloat halfW = self.bounds.size.width * 0.5;
        CGFloat halfH = self.bounds.size.height * 0.5;
        UIEdgeInsets safe = parent.safeAreaInsets;
        CGFloat minX = safe.left + halfW + 6.0;
        CGFloat maxX = MAX(minX, parent.bounds.size.width - safe.right - halfW - 6.0);
        CGFloat minY = safe.top + halfH + 46.0;
        CGFloat maxY = MAX(minY, parent.bounds.size.height - safe.bottom - halfH - 48.0);
        CGFloat nx = fmin(fmax(self.dragStartCenter.x + t.x, minX), maxX);
        CGFloat ny = fmin(fmax(self.dragStartCenter.y + t.y, minY), maxY);
        self.center = CGPointMake(nx, ny);
        if (fabs(t.x) > 8.0) {
            CGPoint v = [pan velocityInView:parent];
            if (fabs(v.x) > 30.0) {
                self.facingRight = (v.x > 0.0);
                [self applyFacingTransform];
            }
        }
    } else {
        CGPoint releaseVel = [pan velocityInView:parent];
        self.isDragging = NO;
        self.state = KyoTokPetStateIdle;
        self.stateUntil = now + 2.2;
        [self clampToSuperviewAnimated:NO];
        [UIView animateWithDuration:0.22 delay:0.0 usingSpringWithDamping:0.65 initialSpringVelocity:0.6 options:0 animations:^{
            self.transform = CGAffineTransformIdentity;
            self.shadowLayer.opacity = 1.0f;
        } completion:nil];
        if ([KyoTokSettings boolForKey:@"pet_gravity"]) {
            CGFloat halfH = self.bounds.size.height * 0.5;
            UIEdgeInsets safe = parent.safeAreaInsets;
            CGFloat floorY = MAX(safe.top + halfH + 54.0, parent.bounds.size.height - safe.bottom - halfH - 58.0);
            if (self.center.y < floorY - 2.0 || releaseVel.y < -120.0) {
                [self startFallingWithVelocityX:(releaseVel.x * 0.55) velocityY:(releaseVel.y * 0.45)];
            } else {
                [self saveNormalizedOverlayPosition];
            }
        } else {
            [self saveNormalizedOverlayPosition];
        }
        [self updateSpriteFrameForNow:now];
    }
}

#pragma mark - Actions & animations

- (void)triggerHappyBurst {
    self.lastInteractionTime = CACurrentMediaTime();
    [self enterHappyWithBounces:1 hearts:YES];
}

- (void)nudgeAtPointInSuperview:(CGPoint)point {
    if (!self.running || ![KyoTokSettings boolForKey:@"pet_enabled"]) return;
    CGFloat dist = hypot(self.center.x - point.x, self.center.y - point.y);
    if (dist < 32.0) {
        self.lastInteractionTime = CACurrentMediaTime();
        if (self.state != KyoTokPetStateHappy) {
            [self enterHappyWithBounces:1 hearts:YES];
        }
    }
}

- (void)applyFacingTransform {
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.spriteLayer.transform = self.facingRight
        ? CATransform3DIdentity
        : CATransform3DMakeScale(-1.0, 1.0, 1.0);
    [CATransaction commit];
}

- (void)performLittleHop {
    CABasicAnimation *hop = [CABasicAnimation animationWithKeyPath:@"position.y"];
    CGFloat base = self.spriteLayer.position.y;
    hop.fromValue = @(base);
    hop.toValue = @(base - (self.mode == KyoTokPetModeBanner ? 5.5 : 7.5));
    hop.duration = 0.13;
    hop.autoreverses = YES;
    hop.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    [self.spriteLayer addAnimation:hop forKey:@"kyoHop"];
}

- (void)enterHappyWithBounces:(NSInteger)bounces hearts:(BOOL)hearts {
    if (self.isDragging) return;
    CFTimeInterval now = CACurrentMediaTime();
    self.state = KyoTokPetStateHappy;
    self.happyBounces = MAX(1, bounces);
    self.happyStartTime = now;
    self.happyDuration = 0.48 * (CFTimeInterval)self.happyBounces;
    self.stateUntil = now + self.happyDuration + 0.12;
    [self updateSpriteFrameForNow:now];

    CAKeyframeAnimation *jump = [CAKeyframeAnimation animationWithKeyPath:@"position.y"];
    CGFloat base = self.spriteLayer.position.y;
    CGFloat amp = (self.mode == KyoTokPetModeBanner) ? 9.0 : 14.0;
    NSMutableArray<NSNumber *> *values = [NSMutableArray array];
    for (NSInteger i = 0; i < self.happyBounces; i++) {
        [values addObject:@(base)];
        [values addObject:@(base - amp)];
    }
    [values addObject:@(base)];
    jump.values = values;
    jump.duration = self.happyDuration;
    jump.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    [self.spriteLayer addAnimation:jump forKey:@"kyoHappyJump"];

    if (hearts) {
        [self spawnParticles:KyoTokHeartImage() count:3 size:(self.mode == KyoTokPetModeBanner ? 8.0 : 11.0) spread:14.0];
    }
}

- (void)spawnParticles:(UIImage *)image count:(NSUInteger)count size:(CGFloat)size spread:(CGFloat)spread {
    if (!image) return;
    for (NSUInteger i = 0; i < count; i++) {
        CALayer *p = [CALayer layer];
        p.contents = (__bridge id)image.CGImage;
        p.magnificationFilter = kCAFilterNearest;
        p.minificationFilter = kCAFilterNearest;
        CGFloat startX = self.bounds.size.width * 0.5 + (KyoTokPetRand() - 0.5) * spread;
        CGFloat startY = 4.0 + KyoTokPetRand() * 6.0;
        p.frame = CGRectMake(startX - size * 0.5, startY - size * 0.5, size, size);
        [self.layer addSublayer:p];

        CGFloat rise = (self.mode == KyoTokPetModeBanner) ? (18.0 + KyoTokPetRand() * 12.0) : (28.0 + KyoTokPetRand() * 20.0);
        CGFloat drift = (KyoTokPetRand() - 0.5) * 18.0;
        CFTimeInterval dur = 0.72 + KyoTokPetRand() * 0.28;

        CABasicAnimation *moveY = [CABasicAnimation animationWithKeyPath:@"position.y"];
        moveY.fromValue = @(p.position.y);
        moveY.toValue = @(p.position.y - rise);

        CABasicAnimation *moveX = [CABasicAnimation animationWithKeyPath:@"position.x"];
        moveX.fromValue = @(p.position.x);
        moveX.toValue = @(p.position.x + drift);

        CAKeyframeAnimation *fade = [CAKeyframeAnimation animationWithKeyPath:@"opacity"];
        fade.values = @[ @0.0, @1.0, @1.0, @0.0 ];
        fade.keyTimes = @[ @0.0, @0.15, @0.65, @1.0 ];

        CAAnimationGroup *group = [CAAnimationGroup animation];
        group.animations = @[ moveY, moveX, fade ];
        group.duration = dur;
        group.beginTime = CACurrentMediaTime() + (CFTimeInterval)i * 0.08;
        group.fillMode = kCAFillModeBoth;
        group.removedOnCompletion = NO;
        [p addAnimation:group forKey:@"kyoParticle"];

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((dur + (CFTimeInterval)i * 0.08 + 0.05) * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [p removeFromSuperlayer];
        });
    }
}

#pragma mark - Autonomous AI & physics step

- (void)stepSimulation {
    UIView *parent = self.superview;
    if (!parent || CGRectIsEmpty(parent.bounds)) return;
    if (!self.positionInitialized) {
        [self placeInitialPosition];
    }

    CFTimeInterval now = CACurrentMediaTime();
    self.tickCount++;

    // Blink scheduler during idle/walk.
    if ((self.state == KyoTokPetStateIdle || self.state == KyoTokPetStateWalk) && now >= self.nextBlinkTime) {
        self.blinkUntil = now + 0.19;
        self.nextBlinkTime = now + 2.4 + KyoTokPetRand() * 3.0;
    }

    // Banner pet settles dynamically onto live snowdrift surface.
    if (self.mode == KyoTokPetModeBanner && !self.isDragging) {
        CGFloat halfH = self.bounds.size.height * 0.5;
        CGFloat floorY = self.surfaceYAtX ? self.surfaceYAtX(self.center.x) : (parent.bounds.size.height - 6.0);
        CGFloat targetY = floorY - halfH + 3.0;
        CGFloat diff = targetY - self.center.y;
        if (diff > 1.5) {
            self.velocityY = MIN(self.velocityY + 420.0 * KYOTOK_PET_TICK_INTERVAL, 260.0);
            CGFloat ny = MIN(targetY, self.center.y + self.velocityY * KYOTOK_PET_TICK_INTERVAL);
            self.center = CGPointMake(self.center.x, ny);
        } else {
            self.velocityY = 0.0;
            self.center = CGPointMake(self.center.x, self.center.y + diff * 0.55);
        }
    }

    if (!self.isDragging && !self.isFalling && now >= self.stateUntil) {
        if (now - self.lastInteractionTime > 28.0 && self.state != KyoTokPetStateSleep && KyoTokPetRand() < 0.45) {
            self.state = KyoTokPetStateSleep;
            self.stateUntil = now + 18.0 + KyoTokPetRand() * 20.0;
            self.nextZzzTime = now + 0.4;
        } else {
            CGFloat roll = KyoTokPetRand();
            if (roll < 0.52) {
                self.state = KyoTokPetStateWalk;
                self.facingRight = (KyoTokPetRand() < 0.5);
                [self applyFacingTransform];
                self.stateUntil = now + 1.8 + KyoTokPetRand() * 2.8;
            } else {
                self.state = KyoTokPetStateIdle;
                self.stateUntil = now + 2.0 + KyoTokPetRand() * 3.0;
            }
        }
    }

    if (self.state == KyoTokPetStateWalk && !self.isDragging && !self.isFalling) {
        CGFloat halfW = self.bounds.size.width * 0.5;
        CGFloat minX = 0.0;
        CGFloat maxX = 0.0;
        if (self.mode == KyoTokPetModeBanner) {
            minX = halfW + 12.0;
            maxX = MAX(minX, parent.bounds.size.width - halfW - 12.0);
        } else {
            UIEdgeInsets safe = parent.safeAreaInsets;
            minX = safe.left + halfW + 10.0;
            maxX = MAX(minX, parent.bounds.size.width - safe.right - halfW - 10.0);
        }
        CGFloat step = self.walkSpeed * KYOTOK_PET_TICK_INTERVAL * (self.facingRight ? 1.0 : -1.0);
        CGFloat nx = self.center.x + step;
        if (nx <= minX) {
            nx = minX;
            self.facingRight = YES;
            [self applyFacingTransform];
        } else if (nx >= maxX) {
            nx = maxX;
            self.facingRight = NO;
            [self applyFacingTransform];
        }
        self.center = CGPointMake(nx, self.center.y);
    }

    if (self.state == KyoTokPetStateSleep && now >= self.nextZzzTime) {
        self.nextZzzTime = now + 1.35;
        [self spawnParticles:KyoTokZzzImage() count:1 size:(self.mode == KyoTokPetModeBanner ? 7.0 : 9.0) spread:6.0];
    }

    [self updateSpriteFrameForNow:now];
}

- (void)updateSpriteFrameForNow:(CFTimeInterval)now {
    if (self.frames.count < KYOTOK_FRAME_COUNT) return;
    NSUInteger frameIdx = 0;
    switch (self.state) {
        case KyoTokPetStateIdle:
            frameIdx = (now < self.blinkUntil) ? 2 : (NSUInteger)((self.tickCount / 4) % 2);
            break;
        case KyoTokPetStateWalk:
            frameIdx = (now < self.blinkUntil) ? 2 : (3 + (NSUInteger)((self.tickCount / 2) % 2));
            break;
        case KyoTokPetStateHappy:
            frameIdx = 5;
            break;
        case KyoTokPetStateSleep:
            frameIdx = 6;
            break;
        case KyoTokPetStateDrag:
            frameIdx = 7;
            break;
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.spriteLayer.contents = (__bridge id)self.frames[frameIdx].CGImage;
    [CATransaction commit];
}

@end
