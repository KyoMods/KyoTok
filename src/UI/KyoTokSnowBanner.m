#import "KyoTokUIPrivate.h"

#pragma mark - Interactive snow physics & drift banner

#define KYOTOK_SNOW_COUNT 80
#define KYOTOK_SPRAY_COUNT 56
#define KYOTOK_DRIFT_BINS 96

typedef struct {
    CGFloat x;
    CGFloat y;
    CGFloat vx;
    CGFloat vy;
    CGFloat radius;
    CGFloat alpha;
    CGFloat phase;
    CGFloat swayAmp;
    CGFloat swayFreq;
    uint8_t layer;
} KyoTokSnowDot;

typedef struct {
    BOOL active;
    CGFloat x;
    CGFloat y;
    CGFloat vx;
    CGFloat vy;
    CGFloat radius;
    CGFloat life;
    CGFloat maxLife;
} KyoTokSnowSpray;

@protocol KyoTokDisplayLinkTarget <NSObject>
- (void)stepWithDisplayLink:(CADisplayLink *)link;
@end

@interface KyoTokDisplayLinkProxy : NSObject
@property (nonatomic, weak) id<KyoTokDisplayLinkTarget> target;
@end

@implementation KyoTokDisplayLinkProxy

- (void)tick:(CADisplayLink *)link {
    id<KyoTokDisplayLinkTarget> target = self.target;
    if (!target) {
        [link invalidate];
        return;
    }
    [target stepWithDisplayLink:link];
}

@end

static inline CGFloat KyoTokRandUnit(void) {
    return (CGFloat)arc4random() / (CGFloat)UINT32_MAX;
}

@interface KyoTokSnowCanvasView : UIView <KyoTokDisplayLinkTarget> {
    KyoTokSnowDot _dots[KYOTOK_SNOW_COUNT];
    KyoTokSnowSpray _sprays[KYOTOK_SPRAY_COUNT];
    CGFloat _drift[KYOTOK_DRIFT_BINS];
    CGFloat _driftScratch[KYOTOK_DRIFT_BINS];
    BOOL _initialized;
    CFTimeInterval _lastTimestamp;
    CFTimeInterval _elapsedTime;
    CFTimeInterval _lastHapticTime;
    NSUInteger _sprayCursor;
}
@property (nonatomic, strong) CADisplayLink *displayLink;
@property (nonatomic, strong) UIImpactFeedbackGenerator *brushHaptic;
- (void)setAnimating:(BOOL)animating;
- (void)brushFromPoint:(CGPoint)from toPoint:(CGPoint)to velocity:(CGPoint)velocity;
- (void)burstAtPoint:(CGPoint)point;
- (CGFloat)surfaceYAtX:(CGFloat)x;
@end

@implementation KyoTokSnowCanvasView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.opaque = NO;
    self.backgroundColor = [UIColor clearColor];
    self.userInteractionEnabled = NO;
    _brushHaptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleSoft];

    KyoTokDisplayLinkProxy *proxy = [KyoTokDisplayLinkProxy new];
    proxy.target = self;
    _displayLink = [CADisplayLink displayLinkWithTarget:proxy selector:@selector(tick:)];
    _displayLink.preferredFrameRateRange = CAFrameRateRangeMake(60, 120, 120);
    _displayLink.paused = YES;
    [_displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    return self;
}

- (void)dealloc {
    [_displayLink invalidate];
}

- (void)setAnimating:(BOOL)animating {
    if (animating) {
        _lastTimestamp = 0.0;
        [self ensureInitializedForSize:self.bounds.size];
    }
    self.displayLink.paused = !(animating && !KyoTokReduceMotion());
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [self ensureInitializedForSize:self.bounds.size];
}

- (void)ensureInitializedForSize:(CGSize)size {
    if (_initialized || size.width < 10.0 || size.height < 10.0) return;
    _initialized = YES;

    for (NSUInteger i = 0; i < KYOTOK_DRIFT_BINS; i++) {
        CGFloat u = (CGFloat)i / (CGFloat)(KYOTOK_DRIFT_BINS - 1);
        CGFloat wave = 7.5 + 3.2 * sin(u * M_PI * 2.2 + 0.6) + 2.0 * cos(u * M_PI * 4.5);
        CGFloat edgeLift = 4.5 * pow(fabs(u - 0.5) * 2.0, 2.0);
        _drift[i] = MAX(4.0, wave + edgeLift);
    }

    for (NSUInteger i = 0; i < KYOTOK_SNOW_COUNT; i++) {
        [self resetDot:&_dots[i] width:size.width randomY:YES height:size.height];
    }
    memset(_sprays, 0, sizeof(_sprays));
    [self setNeedsDisplay];
}

- (void)resetDot:(KyoTokSnowDot *)dot width:(CGFloat)width randomY:(BOOL)randomY height:(CGFloat)height {
    CGFloat r = KyoTokRandUnit();
    if (r < 0.42) {
        dot->layer = 0;
        dot->radius = 0.85 + KyoTokRandUnit() * 0.55;
        dot->vy = 14.0 + KyoTokRandUnit() * 8.0;
        dot->alpha = 0.30 + KyoTokRandUnit() * 0.18;
        dot->swayAmp = 3.0 + KyoTokRandUnit() * 3.0;
        dot->swayFreq = 0.8 + KyoTokRandUnit() * 0.5;
    } else if (r < 0.80) {
        dot->layer = 1;
        dot->radius = 1.45 + KyoTokRandUnit() * 0.70;
        dot->vy = 22.0 + KyoTokRandUnit() * 9.0;
        dot->alpha = 0.54 + KyoTokRandUnit() * 0.22;
        dot->swayAmp = 5.5 + KyoTokRandUnit() * 3.5;
        dot->swayFreq = 1.0 + KyoTokRandUnit() * 0.6;
    } else {
        dot->layer = 2;
        dot->radius = 2.20 + KyoTokRandUnit() * 0.75;
        dot->vy = 30.0 + KyoTokRandUnit() * 11.0;
        dot->alpha = 0.78 + KyoTokRandUnit() * 0.16;
        dot->swayAmp = 7.5 + KyoTokRandUnit() * 4.0;
        dot->swayFreq = 1.15 + KyoTokRandUnit() * 0.55;
    }
    dot->x = KyoTokRandUnit() * width;
    dot->y = randomY ? (KyoTokRandUnit() * MAX(height - 14.0, 10.0)) : (-dot->radius - KyoTokRandUnit() * 12.0);
    dot->vx = 0.0;
    dot->phase = KyoTokRandUnit() * (CGFloat)(M_PI * 2.0);
}

- (CGFloat)driftHeightAtX:(CGFloat)x width:(CGFloat)width {
    if (width <= 0.0) return 0.0;
    CGFloat norm = fmin(fmax(x / width, 0.0), 1.0) * (CGFloat)(KYOTOK_DRIFT_BINS - 1);
    NSUInteger i0 = (NSUInteger)floor(norm);
    NSUInteger i1 = MIN(i0 + 1, KYOTOK_DRIFT_BINS - 1);
    CGFloat frac = norm - (CGFloat)i0;
    return _drift[i0] * (1.0 - frac) + _drift[i1] * frac;
}

- (void)depositSnowAtX:(CGFloat)x amount:(CGFloat)amount width:(CGFloat)width maxHeight:(CGFloat)maxHeight {
    if (width <= 0.0) return;
    CGFloat center = fmin(fmax(x / width, 0.0), 1.0) * (CGFloat)(KYOTOK_DRIFT_BINS - 1);
    NSInteger c = (NSInteger)llround(center);
    static const CGFloat kernel[7] = { 0.05, 0.13, 0.24, 0.32, 0.24, 0.13, 0.05 };
    for (NSInteger offset = -3; offset <= 3; offset++) {
        NSInteger idx = c + offset;
        if (idx < 0 || idx >= KYOTOK_DRIFT_BINS) continue;
        _drift[idx] = fmin(maxHeight, _drift[idx] + amount * kernel[offset + 3]);
    }
}

- (void)relaxDrift {
    const CGFloat maxSlope = 1.35;
    memcpy(_driftScratch, _drift, sizeof(_drift));
    for (NSUInteger i = 0; i < KYOTOK_DRIFT_BINS; i++) {
        CGFloat h = _drift[i];
        CGFloat left = (i > 0) ? _drift[i - 1] : h;
        CGFloat right = (i + 1 < KYOTOK_DRIFT_BINS) ? _drift[i + 1] : h;
        CGFloat diffL = h - left;
        CGFloat diffR = h - right;
        if (diffL > maxSlope) {
            CGFloat flow = (diffL - maxSlope) * 0.20;
            _driftScratch[i] -= flow;
            if (i > 0) _driftScratch[i - 1] += flow;
        }
        if (diffR > maxSlope) {
            CGFloat flow = (diffR - maxSlope) * 0.20;
            _driftScratch[i] -= flow;
            if (i + 1 < KYOTOK_DRIFT_BINS) _driftScratch[i + 1] += flow;
        }
    }
    memcpy(_drift, _driftScratch, sizeof(_drift));
}

- (void)spawnSprayAtPoint:(CGPoint)point velocity:(CGPoint)vel count:(NSUInteger)count {
    for (NSUInteger k = 0; k < count; k++) {
        KyoTokSnowSpray *s = &_sprays[_sprayCursor];
        _sprayCursor = (_sprayCursor + 1) % KYOTOK_SPRAY_COUNT;
        s->active = YES;
        s->x = point.x + (KyoTokRandUnit() - 0.5) * 16.0;
        s->y = point.y + (KyoTokRandUnit() - 0.5) * 10.0;
        s->vx = fmin(fmax(vel.x * 0.22, -140.0), 140.0) + (KyoTokRandUnit() - 0.5) * 90.0;
        s->vy = -35.0 - KyoTokRandUnit() * 75.0 + fmin(vel.y * 0.12, 20.0);
        s->radius = 1.2 + KyoTokRandUnit() * 2.0;
        s->maxLife = 0.42 + KyoTokRandUnit() * 0.34;
        s->life = s->maxLife;
    }
}

- (void)brushFromPoint:(CGPoint)from toPoint:(CGPoint)to velocity:(CGPoint)velocity {
    CGSize size = self.bounds.size;
    if (size.width < 10.0 || size.height < 10.0) return;
    [self ensureInitializedForSize:size];

    CGFloat dx = to.x - from.x;
    CGFloat dy = to.y - from.y;
    CGFloat dist = hypot(dx, dy);
    NSUInteger steps = MAX(1, (NSUInteger)ceil(dist / 4.0));
    CGFloat brushRadius = 24.0;
    CGFloat binWidth = size.width / (CGFloat)(KYOTOK_DRIFT_BINS - 1);
    CGFloat totalCleared = 0.0;
    NSInteger pushDir = (velocity.x >= 0.0) ? 1 : -1;
    CGFloat maxDrift = size.height * 0.36;

    for (NSUInteger s = 0; s <= steps; s++) {
        CGFloat t = (steps == 0) ? 1.0 : ((CGFloat)s / (CGFloat)steps);
        CGFloat px = from.x + dx * t;
        CGFloat py = from.y + dy * t;

        NSInteger minBin = MAX(0, (NSInteger)floor((px - brushRadius) / binWidth));
        NSInteger maxBin = MIN(KYOTOK_DRIFT_BINS - 1, (NSInteger)ceil((px + brushRadius) / binWidth));
        for (NSInteger i = minBin; i <= maxBin; i++) {
            CGFloat bx = (CGFloat)i * binWidth;
            CGFloat hDist = fabs(bx - px);
            if (hDist >= brushRadius) continue;
            CGFloat falloff = cos((hDist / brushRadius) * (CGFloat)M_PI_2);
            CGFloat surfaceY = size.height - _drift[i];
            CGFloat brushBottom = py + brushRadius * 0.72 * falloff;
            if (brushBottom > surfaceY && _drift[i] > 0.0) {
                CGFloat targetDrift = fmax(0.0, size.height - brushBottom);
                CGFloat carve = (_drift[i] - targetDrift) * (0.55 + 0.35 * falloff);
                CGFloat removed = fmin(_drift[i], fmax(carve, 0.0));
                _drift[i] -= removed;
                totalCleared += removed;

                NSInteger pushIdx = i + pushDir * 4;
                if (pushIdx >= 0 && pushIdx < KYOTOK_DRIFT_BINS && removed > 0.2) {
                    _drift[pushIdx] = fmin(maxDrift, _drift[pushIdx] + removed * 0.16);
                }
            }
        }
    }

    for (NSUInteger i = 0; i < KYOTOK_SNOW_COUNT; i++) {
        CGFloat d = hypot(_dots[i].x - to.x, _dots[i].y - to.y);
        if (d < 40.0) {
            CGFloat factor = (1.0 - d / 40.0);
            _dots[i].vx += fmin(fmax(velocity.x * 0.14, -95.0), 95.0) * factor;
        }
    }

    if (totalCleared > 0.6) {
        NSUInteger puffs = (NSUInteger)fmin(8.0, 2.0 + totalCleared * 0.22);
        [self spawnSprayAtPoint:to velocity:velocity count:puffs];
        CFTimeInterval now = CACurrentMediaTime();
        if (now - _lastHapticTime > 0.065) {
            _lastHapticTime = now;
            [self.brushHaptic impactOccurredWithIntensity:0.36];
        }
    }
    [self setNeedsDisplay];
}

- (void)burstAtPoint:(CGPoint)point {
    [self brushFromPoint:CGPointMake(point.x - 10.0, point.y)
                 toPoint:CGPointMake(point.x + 10.0, point.y)
                velocity:CGPointMake(0.0, -60.0)];
    [self spawnSprayAtPoint:point velocity:CGPointMake(0.0, -40.0) count:6];
    [self setNeedsDisplay];
}

- (CGFloat)surfaceYAtX:(CGFloat)x {
    CGSize size = self.bounds.size;
    if (!_initialized || self.hidden || size.height < 10.0) {
        return MAX(0.0, size.height - 4.0);
    }
    CGFloat h = [self driftHeightAtX:x width:size.width];
    return MAX(18.0, size.height - h);
}

- (void)stepWithDisplayLink:(CADisplayLink *)link {
    CGSize size = self.bounds.size;
    if (size.width < 10.0 || size.height < 10.0) return;
    [self ensureInitializedForSize:size];

    CFTimeInterval ts = link.timestamp;
    CGFloat dt = (_lastTimestamp > 0.0) ? (CGFloat)(ts - _lastTimestamp) : (1.0 / 60.0);
    _lastTimestamp = ts;
    dt = fmin(fmax(dt, 0.001), 0.05);
    _elapsedTime += dt;

    CGFloat maxDrift = size.height * 0.34;
    for (NSUInteger i = 0; i < KYOTOK_SNOW_COUNT; i++) {
        KyoTokSnowDot *dot = &_dots[i];
        CGFloat sway = sin(_elapsedTime * dot->swayFreq + dot->phase) * dot->swayAmp;
        dot->x += (sway + dot->vx) * dt;
        dot->vx *= pow(0.08, dt);
        dot->y += dot->vy * dt;

        if (dot->x < -6.0) dot->x += size.width + 12.0;
        if (dot->x > size.width + 6.0) dot->x -= size.width + 12.0;

        CGFloat groundY = size.height - [self driftHeightAtX:dot->x width:size.width];
        if (dot->y >= groundY - dot->radius * 0.3) {
            CGFloat deposit = 0.24 + dot->radius * 0.22;
            [self depositSnowAtX:dot->x amount:deposit width:size.width maxHeight:maxDrift];
            [self resetDot:dot width:size.width randomY:NO height:size.height];
        }
    }

    for (NSUInteger i = 0; i < KYOTOK_SPRAY_COUNT; i++) {
        KyoTokSnowSpray *s = &_sprays[i];
        if (!s->active) continue;
        s->life -= dt;
        if (s->life <= 0.0) {
            s->active = NO;
            continue;
        }
        s->vy += 240.0 * dt;
        s->vx *= pow(0.25, dt);
        s->x += s->vx * dt;
        s->y += s->vy * dt;
    }

    [self relaxDrift];
    [self setNeedsDisplay];
}

- (CGMutablePathRef)createDriftCrestPathForSize:(CGSize)size yOffset:(CGFloat)yOffset {
    CGMutablePathRef path = CGPathCreateMutable();
    CGFloat binWidth = size.width / (CGFloat)(KYOTOK_DRIFT_BINS - 1);
    CGFloat y0 = size.height - _drift[0] - yOffset;
    CGPathMoveToPoint(path, NULL, 0.0, y0);

    for (NSUInteger i = 0; i < KYOTOK_DRIFT_BINS - 1; i++) {
        CGFloat x1 = (CGFloat)i * binWidth;
        CGFloat y1 = size.height - _drift[i] - yOffset;
        CGFloat x2 = (CGFloat)(i + 1) * binWidth;
        CGFloat y2 = size.height - _drift[i + 1] - yOffset;
        CGFloat midX = (x1 + x2) * 0.5;
        CGFloat midY = (y1 + y2) * 0.5;
        CGPathAddQuadCurveToPoint(path, NULL, x1, y1, midX, midY);
    }

    CGFloat yLast = size.height - _drift[KYOTOK_DRIFT_BINS - 1] - yOffset;
    CGPathAddLineToPoint(path, NULL, size.width, yLast);
    return path;
}

- (CGPathRef)createClosedDriftPathFromCrest:(CGPathRef)crest size:(CGSize)size {
    CGMutablePathRef path = CGPathCreateMutableCopy(crest);
    CGPathAddLineToPoint(path, NULL, size.width, size.height + 2.0);
    CGPathAddLineToPoint(path, NULL, 0.0, size.height + 2.0);
    CGPathCloseSubpath(path);
    return path;
}

- (void)drawRect:(CGRect)rect {
    if (!_initialized) return;
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;
    CGSize size = self.bounds.size;

    for (NSUInteger i = 0; i < KYOTOK_SNOW_COUNT; i++) {
        KyoTokSnowDot dot = _dots[i];
        CGFloat fadeTop = fmin(fmax((dot.y + 4.0) / 14.0, 0.0), 1.0);
        CGFloat alpha = dot.alpha * fadeTop;
        if (alpha <= 0.01) continue;
        CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, alpha);
        CGRect r = CGRectMake(dot.x - dot.radius, dot.y - dot.radius, dot.radius * 2.0, dot.radius * 2.0);
        CGContextFillEllipseInRect(ctx, r);
    }

    CGMutablePathRef backCrest = [self createDriftCrestPathForSize:size yOffset:2.0];
    CGPathRef backPath = [self createClosedDriftPathFromCrest:backCrest size:size];
    CGContextSaveGState(ctx);
    CGContextAddPath(ctx, backPath);
    CGContextSetRGBFillColor(ctx, 0.88, 0.93, 1.0, 0.22);
    CGContextFillPath(ctx);
    CGContextRestoreGState(ctx);
    CGPathRelease(backPath);
    CGPathRelease(backCrest);

    CGMutablePathRef mainCrest = [self createDriftCrestPathForSize:size yOffset:0.0];
    CGPathRef mainPath = [self createClosedDriftPathFromCrest:mainCrest size:size];
    CGContextSaveGState(ctx);
    CGContextAddPath(ctx, mainPath);
    CGContextClip(ctx);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat gradColors[] = {
        1.00, 1.00, 1.00, 0.94,
        0.93, 0.96, 1.00, 0.82
    };
    CGFloat gradLocs[] = { 0.0, 1.0 };
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, gradColors, gradLocs, 2);
    CGContextDrawLinearGradient(ctx,
                                grad,
                                CGPointMake(0.0, size.height - size.height * 0.36),
                                CGPointMake(0.0, size.height),
                                kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);
    CGContextRestoreGState(ctx);

    CGContextSaveGState(ctx);
    CGContextAddPath(ctx, mainCrest);
    CGContextSetRGBStrokeColor(ctx, 1.0, 1.0, 1.0, 0.94);
    CGContextSetLineWidth(ctx, 0.9);
    CGContextStrokePath(ctx);
    CGContextRestoreGState(ctx);
    CGPathRelease(mainPath);
    CGPathRelease(mainCrest);

    for (NSUInteger i = 0; i < KYOTOK_SPRAY_COUNT; i++) {
        KyoTokSnowSpray s = _sprays[i];
        if (!s.active) continue;
        CGFloat frac = fmin(fmax(s.life / s.maxLife, 0.0), 1.0);
        CGFloat r = s.radius * (0.45 + 0.55 * frac);
        CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, 0.90 * frac);
        CGContextFillEllipseInRect(ctx, CGRectMake(s.x - r, s.y - r, r * 2.0, r * 2.0));
    }
}

@end

#pragma mark - Clean glass snow banner (the single rich moment)

@implementation KyoTokBannerView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    // Calm tinted glass window — no stacked atmosphere gradients, corner sheen, or heavy border.
    self.backgroundColor = KyoTokReduceTransparency()
        ? [UIColor colorWithRed:0.11 green:0.12 blue:0.14 alpha:1.0]
        : [UIColor colorWithWhite:1.0 alpha:0.06];
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.cornerRadius = 22.0;
    self.layer.borderWidth = 0.5;
    self.layer.borderColor = KyoTokCardBorderColor().CGColor;
    self.clipsToBounds = YES;

    _snowCanvas = [[KyoTokSnowCanvasView alloc] initWithFrame:self.bounds];
    _snowCanvas.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self addSubview:_snowCanvas];

    _petView = [[KyoTokPetView alloc] initWithMode:KyoTokPetModeBanner];
    __weak KyoTokSnowCanvasView *weakSnow = _snowCanvas;
    __weak typeof(self) weakBanner = self;
    _petView.surfaceYAtX = ^CGFloat(CGFloat x) {
        KyoTokSnowCanvasView *snow = weakSnow;
        KyoTokBannerView *banner = weakBanner;
        if (!snow || !banner) return 124.0;
        if (snow.hidden) return banner.bounds.size.height - 4.0;
        return [snow surfaceYAtX:x];
    };
    [self addSubview:_petView];

    _titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _titleLabel.attributedText = [[NSAttributedString alloc] initWithString:@"KyoTok" attributes:@{
        NSFontAttributeName: KyoTokRoundedFont(30.0, UIFontWeightBold),
        NSForegroundColorAttributeName: KyoTokTextPrimary(),
        NSKernAttributeName: @(-0.6),
    }];
    _titleLabel.textAlignment = NSTextAlignmentLeft;
    _titleLabel.userInteractionEnabled = NO;
    _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _titleLabel.accessibilityTraits = UIAccessibilityTraitHeader;
    [self addSubview:_titleLabel];

    _versionLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _versionLabel.text = [KyoTokSettings modVersion];
    _versionLabel.font = [UIFont monospacedDigitSystemFontOfSize:12.5 weight:UIFontWeightMedium];
    _versionLabel.textColor = KyoTokTextMuted();
    _versionLabel.textAlignment = NSTextAlignmentRight;
    _versionLabel.userInteractionEnabled = NO;
    _versionLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_versionLabel];

    [NSLayoutConstraint activateConstraints:@[
        [_titleLabel.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:KyoTokSpaceLG],
        [_titleLabel.topAnchor constraintEqualToAnchor:self.topAnchor constant:KyoTokSpaceMD + 2.0],

        [_versionLabel.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-KyoTokSpaceLG],
        [_versionLabel.firstBaselineAnchor constraintEqualToAnchor:_titleLabel.firstBaselineAnchor],
    ]];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleBrushPan:)];
    pan.maximumNumberOfTouches = 1;
    pan.delegate = self;
    [self addGestureRecognizer:pan];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleSnowTap:)];
    [self addGestureRecognizer:tap];
    return self;
}

- (void)setAnimating:(BOOL)animating {
    BOOL snowEnabled = [KyoTokSettings boolForKey:@"banner_snow"];
    [self.snowCanvas setAnimating:(animating && snowEnabled)];
    [self.petView setRunning:animating];
}

- (void)setSnowVisible:(BOOL)visible {
    self.snowCanvas.hidden = !visible;
    if (!visible) {
        [self.snowCanvas setAnimating:NO];
    }
}

- (void)handleBrushPan:(UIPanGestureRecognizer *)pan {
    CGPoint location = [pan locationInView:self.snowCanvas];
    CGPoint velocity = [pan velocityInView:self.snowCanvas];
    if (pan.state == UIGestureRecognizerStateBegan) {
        CGPoint translation = [pan translationInView:self.snowCanvas];
        CGPoint start = CGPointMake(location.x - translation.x, location.y - translation.y);
        [self.snowCanvas brushFromPoint:start toPoint:location velocity:velocity];
        [self.petView nudgeAtPointInSuperview:location];
        self.lastBrushPoint = location;
    } else if (pan.state == UIGestureRecognizerStateChanged) {
        [self.snowCanvas brushFromPoint:self.lastBrushPoint toPoint:location velocity:velocity];
        [self.petView nudgeAtPointInSuperview:location];
        self.lastBrushPoint = location;
    }
}

- (void)handleSnowTap:(UITapGestureRecognizer *)tap {
    CGPoint location = [tap locationInView:self.snowCanvas];
    [self.snowCanvas burstAtPoint:location];
    [self.petView nudgeAtPointInSuperview:location];
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    return YES;
}

@end

