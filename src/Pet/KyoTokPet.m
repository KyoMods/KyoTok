#import "KyoTokPet.h"
#import "KyoTokPetSprites.h"
#import "KyoTokPetSurfaces.h"
#import "KyoTokSettings.h"
#import <QuartzCore/QuartzCore.h>
#import <math.h>
#import <stdlib.h>

static inline CGFloat KyoTokPetRand(void) {
    return (CGFloat)arc4random() / (CGFloat)UINT32_MAX;
}

static const CGFloat KyoTokPetGravity = 1220.0;
static const CGFloat KyoTokPetTerminalVelocity = 780.0;

static CGFloat KyoTokPetClamp(CGFloat value, CGFloat lower, CGFloat upper) {
    return MIN(MAX(value, lower), upper);
}

static BOOL KyoTokPetAboveLedge(CGFloat x, CGRect frame) {
    return !CGRectIsEmpty(frame) && x >= CGRectGetMinX(frame) && x <= CGRectGetMaxX(frame);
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
@property (nonatomic, strong) CADisplayLink *physicsLink;
@property (nonatomic, assign) CFTimeInterval lastPhysicsTimestamp;
@property (nonatomic) BOOL isFalling;
@property (nonatomic) BOOL grounded;
@property (nonatomic) BOOL reduceMotion;
@property (nonatomic) CFTimeInterval nextSurfaceSample;
@property (nonatomic, strong) NSArray<KyoTokPetSurface *> *surfaces;
@property (nonatomic, strong) KyoTokPetSurface *support;
@property (nonatomic, strong) KyoTokPetSurface *commentSurface;
@property (nonatomic) CGFloat supportOffsetX;
@property (nonatomic) CGRect lastCommentFrame;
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
    _lastCommentFrame = CGRectNull;
    _reduceMotion = UIAccessibilityIsReduceMotionEnabled();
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
    [nc addObserver:self selector:@selector(handleMotionPreference) name:UIAccessibilityReduceMotionStatusDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(handleEnterBackground) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [nc addObserver:self selector:@selector(handleEnterForeground) name:UIApplicationWillEnterForegroundNotification object:nil];
    [nc addObserver:self selector:@selector(handleEnterBackground) name:UISceneDidEnterBackgroundNotification object:nil];
    [nc addObserver:self selector:@selector(handleEnterForeground) name:UISceneWillEnterForegroundNotification object:nil];
    return self;
}

- (void)dealloc {
    [self.animTimer invalidate];
    [self.physicsLink invalidate];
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
    CGRect hitBounds = self.bounds;
    return CGRectContainsPoint(hitBounds, point) ? self : nil;
}

- (void)didMoveToSuperview {
    [super didMoveToSuperview];
    if (self.superview && !self.positionInitialized) {
        [self placeInitialPosition];
    }
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self updateTimerState];
}

- (CGRect)overlayCenterLimits {
    UIView *parent = self.superview;
    CGRect safe = UIEdgeInsetsInsetRect(parent.bounds, parent.safeAreaInsets);
    CGFloat marginX = CGRectGetWidth(self.bounds) * 0.5 + 6.0;
    CGFloat marginY = CGRectGetHeight(self.bounds) * 0.5;
    return CGRectMake(CGRectGetMinX(safe) + marginX, CGRectGetMinY(safe) + marginY + 4.0,
                      MAX(0.0, CGRectGetWidth(safe) - marginX * 2.0),
                      MAX(0.0, CGRectGetHeight(safe) - marginY * 2.0 - 6.0));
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
        CGRect limits = [self overlayCenterLimits];
        CGFloat cx = CGRectGetMinX(limits) + CGRectGetWidth(limits) * 0.24;
        CGFloat cy = CGRectGetMaxY(limits) - MIN(64.0, CGRectGetHeight(limits));
        if ([KyoTokSettings hasSavedPetPosition]) {
            double fx = 0.24;
            double fy = 1.0;
            [KyoTokSettings getSavedPetPositionX:&fx y:&fy];
            cx = CGRectGetMinX(limits) + CGRectGetWidth(limits) * fx;
            cy = CGRectGetMinY(limits) + CGRectGetHeight(limits) * fy;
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

    CGPoint c = self.center;
    if (self.mode == KyoTokPetModeBanner) {
        CGFloat halfW = self.bounds.size.width * 0.5;
        CGFloat halfH = self.bounds.size.height * 0.5;
        CGFloat minX = halfW + 10.0;
        CGFloat maxX = MAX(minX, parent.bounds.size.width - halfW - 10.0);
        c.x = fmin(fmax(c.x, minX), maxX);
        CGFloat floorY = self.surfaceYAtX ? self.surfaceYAtX(c.x) : (parent.bounds.size.height - 6.0);
        c.y = floorY - halfH + 3.0;
    } else {
        CGRect limits = [self overlayCenterLimits];
        c.x = KyoTokPetClamp(c.x, CGRectGetMinX(limits), CGRectGetMaxX(limits));
        c.y = KyoTokPetClamp(c.y, CGRectGetMinY(limits), CGRectGetMaxY(limits));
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
    CGRect limits = [self overlayCenterLimits];
    double fx = CGRectGetWidth(limits) > 0.0 ? (self.center.x - CGRectGetMinX(limits)) / CGRectGetWidth(limits) : 0.24;
    double fy = CGRectGetHeight(limits) > 0.0 ? (self.center.y - CGRectGetMinY(limits)) / CGRectGetHeight(limits) : 1.0;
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

- (void)stopPhysics {
    [self.physicsLink invalidate];
    self.physicsLink = nil;
    self.lastPhysicsTimestamp = 0.0;
    self.nextSurfaceSample = 0.0;
    self.surfaces = nil;
    self.support = nil;
    self.commentSurface = nil;
    self.lastCommentFrame = CGRectNull;
    self.grounded = NO;
    self.isFalling = NO;
    self.velocityX = 0.0;
    self.velocityY = 0.0;
}

- (void)startFallingWithVelocityX:(CGFloat)vx velocityY:(CGFloat)vy {
    self.support = nil;
    self.grounded = NO;
    self.isFalling = YES;
    self.velocityX = KyoTokPetClamp(vx, -550.0, 550.0);
    self.velocityY = KyoTokPetClamp(vy, -490.0, KyoTokPetTerminalVelocity);
}

- (void)setWalkingDirection:(BOOL)right {
    if (self.facingRight == right) return;
    self.facingRight = right;
    [self applyFacingTransform];
}

- (void)refreshSurfacesInHost:(UIView *)host time:(CFTimeInterval)time {
    if (time < self.nextSurfaceSample) return;
    self.nextSurfaceSample = time + (self.reduceMotion ? 0.15 : 1.0 / 12.0);
    self.surfaces = KyoTokPetScanSurfaces(host);
    KyoTokPetSurface *support = self.support;
    KyoTokPetSurface *comments = nil;
    KyoTokPetSurface *updatedSupport = nil;
    for (KyoTokPetSurface *surface in self.surfaces) {
        if (surface.kind == KyoTokPetSurfaceComments) comments = surface;
        if (support.view && surface.view == support.view && surface.textLayer == support.textLayer &&
            surface.kind == support.kind && surface.lineIndex == support.lineIndex &&
            (surface.text == support.text || [surface.text isEqualToString:support.text])) {
            updatedSupport = surface;
        }
    }
    if (support && !updatedSupport) {
        [self startFallingWithVelocityX:0.0 velocityY:0.0];
    } else {
        self.support = updatedSupport;
    }
    if (self.commentSurface.view != comments.view) self.lastCommentFrame = CGRectNull;
    self.commentSurface = comments;
}

- (void)landOnSurface:(KyoTokPetSurface *)surface fullFrame:(CGRect)frame now:(CFTimeInterval)now {
    BOOL wasFalling = self.isFalling;
    self.isFalling = NO;
    self.grounded = YES;
    self.velocityX = 0.0;
    self.velocityY = 0.0;
    self.support = surface;
    self.supportOffsetX = surface ? self.center.x - CGRectGetMinX(frame) : 0.0;
    if (wasFalling && self.state == KyoTokPetStateDrag) {
        self.state = KyoTokPetStateIdle;
        self.stateUntil = now + 0.6;
        [self updateSpriteFrameForNow:now];
    }
    if (wasFalling) [self saveNormalizedOverlayPosition];
}

- (BOOL)hopFromLedge:(CGFloat)y toward:(CGFloat)direction {
    CGFloat closest = 80.0;
    CGRect destination = CGRectNull;
    for (KyoTokPetSurface *candidate in self.surfaces) {
        CGRect frame = candidate.sampledFrame;
        if (candidate == self.support || CGRectIsEmpty(frame)) continue;
        CGFloat edge = direction > 0.0 ? CGRectGetMinX(frame) : CGRectGetMaxX(frame);
        CGFloat dx = (edge - self.center.x) * direction;
        CGFloat dy = CGRectGetMinY(frame) - y;
        if (dx >= 5.0 && dx < closest && dy >= -19.0 && dy <= 65.0) {
            closest = dx;
            destination = frame;
        }
    }
    if (CGRectIsNull(destination)) return NO;
    CGFloat dy = CGRectGetMinY(destination) - y;
    const CGFloat lift = 255.0;
    CGFloat time = (lift + sqrt(lift * lift + 2.0 * KyoTokPetGravity * dy)) / KyoTokPetGravity;
    CGFloat offset = MIN(8.0, CGRectGetWidth(destination) * 0.4);
    [self startFallingWithVelocityX:direction * (closest + offset) / time velocityY:-lift];
    return YES;
}

- (void)stepPhysics:(CADisplayLink *)link {
    UIView *host = self.superview;
    if (!host.window || CGRectIsEmpty(host.bounds)) return;
    CFTimeInterval now = link.timestamp;
    CGFloat dt = self.lastPhysicsTimestamp > 0.0 ? MIN(0.05, now - self.lastPhysicsTimestamp) : 1.0 / 60.0;
    self.lastPhysicsTimestamp = now;
    BOOL wasOnBottom = self.grounded && (!self.support || self.support.kind == KyoTokPetSurfaceTabBar);
    [self refreshSurfacesInHost:host time:now];

    CGRect previousSheet = self.lastCommentFrame;
    CGRect fullSheet = CGRectNull;
    CGRect sheet = [self.commentSurface visibleFrameInHost:host fullFrame:&fullSheet];
    self.lastCommentFrame = sheet;
    if (self.isDragging) return;

    CGRect limits = [self overlayCenterLimits];
    CGFloat minX = CGRectGetMinX(limits), maxX = CGRectGetMaxX(limits);
    CGFloat halfH = CGRectGetHeight(self.bounds) * 0.5;
    CGFloat floorY = CGRectGetMaxY(limits) + halfH;
    CGPoint center = self.center;
    CGFloat foot = center.y + halfH;
    CGFloat sheetY = CGRectGetMinY(sheet);
    BOOL loweringSheet = !CGRectIsEmpty(previousSheet) && sheetY > CGRectGetMinY(previousSheet) + 0.2;
    BOOL sheetRisesUnderFoot = !CGRectIsEmpty(previousSheet) && CGRectGetMinY(previousSheet) >= foot - 1.0 &&
        sheetY < CGRectGetMinY(previousSheet) - 0.25;
    if (self.support != self.commentSurface && KyoTokPetAboveLedge(center.x, sheet) &&
        sheetY <= foot && (sheetRisesUnderFoot || (CGRectIsNull(previousSheet) && wasOnBottom &&
                                                   foot - sheetY < 48.0))) {
        self.center = CGPointMake(center.x, sheetY - halfH);
        [self landOnSurface:self.commentSurface fullFrame:fullSheet now:now];
        return;
    }

    CGFloat walk = !self.reduceMotion && self.state == KyoTokPetStateWalk ? self.walkSpeed : 0.0;
    CGFloat direction = self.facingRight ? 1.0 : -1.0;
    if (self.grounded) {
        KyoTokPetSurface *support = self.support;
        CGRect fullSupport = CGRectNull;
        CGRect ledge = CGRectMake(minX, floorY, maxX - minX, 2.0);
        if (support) ledge = [support visibleFrameInHost:host fullFrame:&fullSupport];
        BOOL loweredSheet = support && support.kind == KyoTokPetSurfaceComments &&
            (CGRectGetMinY(ledge) - foot > 0.65);
        if (CGRectIsEmpty(ledge) || loweredSheet) {
            [self startFallingWithVelocityX:direction * walk velocityY:0.0];
        } else {
            CGFloat baseX = support ? CGRectGetMinX(fullSupport) + self.supportOffsetX : center.x;
            CGFloat left = MAX(minX, CGRectGetMinX(ledge));
            CGFloat right = MIN(maxX, CGRectGetMaxX(ledge));
            CGFloat x = baseX + direction * walk * dt;
            CGFloat y = CGRectGetMinY(ledge) - halfH;
            if (left > right || baseX < left - 2.0 || baseX > right + 2.0) {
                [self startFallingWithVelocityX:direction * walk velocityY:0.0];
            } else if (x >= left && x <= right) {
                CGPoint next = CGPointMake(x, KyoTokPetClamp(y, CGRectGetMinY(limits), CGRectGetMaxY(limits)));
                if (!CGPointEqualToPoint(self.center, next)) self.center = next;
                if (support) self.supportOffsetX = x - CGRectGetMinX(fullSupport);
                return;
            } else {
                BOOL screenEdge = x < minX || x > maxX;
                if (!screenEdge && KyoTokPetRand() < 0.30 && [self hopFromLedge:foot toward:direction]) return;
                if (screenEdge || KyoTokPetRand() < 0.58) {
                    [self setWalkingDirection:!self.facingRight];
                    CGFloat edgeX = KyoTokPetClamp(x, left, right);
                    self.center = CGPointMake(edgeX, y);
                    if (support) self.supportOffsetX = edgeX - CGRectGetMinX(fullSupport);
                    return;
                }
                // Place the feet just past the ledge before gravity resumes.
                self.center = CGPointMake(x + direction, center.y);
                [self startFallingWithVelocityX:direction * walk velocityY:0.0];
                return;
            }
        }
    }

    center = self.center;
    foot = center.y + halfH;
    self.velocityY = MIN(self.velocityY + KyoTokPetGravity * dt, KyoTokPetTerminalVelocity);
    CGFloat x = center.x + self.velocityX * dt;
    CGFloat y = center.y + self.velocityY * dt;
    if (x < minX || x > maxX) {
        x = KyoTokPetClamp(x, minX, maxX);
        self.velocityX *= -0.30;
        [self setWalkingDirection:(self.velocityX > 0.0)];
    }
    if (y < CGRectGetMinY(limits)) {
        y = CGRectGetMinY(limits);
        self.velocityY = MAX(0.0, -self.velocityY * 0.18);
    }

    KyoTokPetSurface *landing = nil;
    CGRect landingFrame = CGRectNull;
    CGFloat nextFoot = y + halfH;
    CGFloat landingY = floorY;
    if (self.velocityY >= 0.0) {
        for (KyoTokPetSurface *candidate in self.surfaces) {
            if (candidate.kind == KyoTokPetSurfaceComments && loweringSheet) continue;
            CGRect frame = candidate.kind == KyoTokPetSurfaceComments ? sheet : candidate.sampledFrame;
            if (CGRectIsEmpty(frame) || x < CGRectGetMinX(frame) - 16.0 || x > CGRectGetMaxX(frame) + 16.0 ||
                CGRectGetMinY(frame) < foot - 9.0 || CGRectGetMinY(frame) > nextFoot + 18.0) continue;
            CGRect full = CGRectNull;
            frame = [candidate visibleFrameInHost:host fullFrame:&full];
            CGFloat edge = CGRectGetMinY(frame);
            if (KyoTokPetAboveLedge(x, frame) && edge >= foot - 0.75 && edge <= nextFoot &&
                edge >= CGRectGetMinY(limits) + halfH && edge <= landingY) {
                landing = candidate;
                landingFrame = full;
                landingY = edge;
            }
        }
    }
    if (landing || nextFoot >= floorY) {
        self.center = CGPointMake(x, landingY - halfH);
        CGFloat impact = self.velocityY;
        if (!self.reduceMotion && impact > 135.0 && landing.kind != KyoTokPetSurfaceComments) {
            self.velocityY = -impact * 0.23;
            self.velocityX *= 0.40;
            [self performSquashBounceWithIntensity:MIN(impact / 600.0, 1.0)];
        } else {
            [self landOnSurface:landing fullFrame:landingFrame now:now];
        }
        return;
    }

    self.center = CGPointMake(x, y);
    self.isFalling = YES;
    if (self.velocityY > 160.0 && self.state != KyoTokPetStateDrag) {
        self.state = KyoTokPetStateDrag;
        [self updateSpriteFrameForNow:now];
    }
}

- (void)performSquashBounceWithIntensity:(CGFloat)intensity {
    CAKeyframeAnimation *squash = [CAKeyframeAnimation animationWithKeyPath:@"transform"];
    squash.additive = YES;
    squash.values = @[
        [NSValue valueWithCATransform3D:CATransform3DIdentity],
        [NSValue valueWithCATransform3D:CATransform3DMakeScale(1.0 + 0.20 * intensity, 1.0 - 0.18 * intensity, 1.0)],
        [NSValue valueWithCATransform3D:CATransform3DIdentity],
    ];
    squash.keyTimes = @[ @0, @0.28, @1 ];
    squash.duration = 0.22;
    [self.spriteLayer addAnimation:squash forKey:@"kyoLanding"];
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
    BOOL shouldTick = self.running && enabled && !self.appInBackground && self.window != nil;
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
    BOOL usesPhysics = shouldTick && self.mode == KyoTokPetModeOverlay && [KyoTokSettings boolForKey:@"pet_gravity"];
    if (usesPhysics && !self.physicsLink) {
        KyoTokPetDisplayLinkProxy *proxy = [KyoTokPetDisplayLinkProxy new];
        proxy.target = self;
        proxy.action = @selector(stepPhysics:);
        self.physicsLink = [CADisplayLink displayLinkWithTarget:proxy selector:@selector(tick:)];
        self.physicsLink.preferredFramesPerSecond = self.reduceMotion ? 30 : 60;
        [self.physicsLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    } else if (!usesPhysics && self.physicsLink) {
        [self stopPhysics];
    }
}

- (void)handleSettingsChanged:(NSNotification *)note {
    NSString *changed = note.userInfo[KyoTokChangedSettingKey];
    if ([changed isEqualToString:@"pet_enabled"] ||
        [changed isEqualToString:@"pet_id"] ||
        [changed isEqualToString:@"accent_color"] ||
        [changed isEqualToString:@"pet_gravity"] ||
        [changed isEqualToString:@"__restore__"] ||
        [changed isEqualToString:@"__reset__"]) {
        [self refreshAppearance];
        if ([changed isEqualToString:@"pet_id"]) {
            [self enterHappyWithBounces:1 hearts:NO];
        } else if ([changed isEqualToString:@"__reset__"] || [changed isEqualToString:@"__restore__"]) {
            [self stopPhysics];
            self.positionInitialized = NO;
            [self placeInitialPosition];
            [self updateTimerState];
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

- (void)handleMotionPreference {
    self.reduceMotion = UIAccessibilityIsReduceMotionEnabled();
    self.physicsLink.preferredFramesPerSecond = self.reduceMotion ? 30 : 60;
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
        [self startFallingWithVelocityX:0.0 velocityY:0.0];
        self.isFalling = NO;
        self.isDragging = YES;
        self.dragStartCenter = self.center;
        self.state = KyoTokPetStateDrag;
        UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
        [haptic impactOccurred];
        [UIView animateWithDuration:0.12 animations:^{
            self.transform = self.reduceMotion ? CGAffineTransformIdentity : CGAffineTransformMakeScale(1.08, 1.08);
            self.shadowLayer.opacity = 0.25f;
        }];
        [self updateSpriteFrameForNow:now];
    } else if (pan.state == UIGestureRecognizerStateChanged) {
        CGPoint t = [pan translationInView:parent];
        self.center = CGPointMake(self.dragStartCenter.x + t.x, self.dragStartCenter.y + t.y);
        [self clampToSuperviewAnimated:NO];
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
        if (self.physicsLink) {
            self.nextSurfaceSample = 0.0;
            BOOL fling = !self.reduceMotion && pan.state == UIGestureRecognizerStateEnded;
            [self startFallingWithVelocityX:fling ? releaseVel.x * 0.55 : 0.0
                                 velocityY:fling ? releaseVel.y * 0.45 : 0.0];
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
    if (self.reduceMotion) return;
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

    if (self.reduceMotion) return;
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

    if (self.state == KyoTokPetStateWalk && !self.isDragging && !self.isFalling &&
        !self.physicsLink && !self.reduceMotion) {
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
