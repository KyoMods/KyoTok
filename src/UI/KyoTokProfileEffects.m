#import "KyoTokProfileEffects.h"
#import "KyoTokSettings.h"
#import <QuartzCore/QuartzCore.h>
#import <math.h>
#import <objc/runtime.h>

#define KYOTOK_PROFILE_SNOW_COUNT 68
#define KYOTOK_PROFILE_LEAF_COUNT 26
#define KYOTOK_PROFILE_SAKURA_COUNT 28
#define KYOTOK_PROFILE_RAIN_COUNT 86
#define KYOTOK_PROFILE_RIPPLE_COUNT 12
#define KYOTOK_PROFILE_FIREFLY_COUNT 22
#define KYOTOK_PROFILE_SPARK_COUNT 42
#define KYOTOK_PROFILE_MATRIX_COLS 20
#define KYOTOK_PROFILE_MATRIX_TRAIL 14

typedef struct {
    CGFloat x;
    CGFloat y;
    CGFloat vy;
    CGFloat radius;
    CGFloat alpha;
    CGFloat phase;
    CGFloat swayAmp;
    CGFloat swayFreq;
    CGFloat rot;
    CGFloat rotSpeed;
    uint8_t layer;
} KyoTokProfileSnowFlake;

typedef struct {
    CGFloat x;
    CGFloat y;
    CGFloat vy;
    CGFloat size;
    CGFloat alpha;
    CGFloat phase;
    CGFloat swayAmp;
    CGFloat swayFreq;
    CGFloat rot;
    CGFloat rotSpeed;
    CGFloat flipPhase;
    CGFloat flipSpeed;
    uint8_t colorIndex;
    uint8_t variant;
} KyoTokProfileLeaf;

typedef struct {
    CGFloat x;
    CGFloat y;
    CGFloat vy;
    CGFloat length;
    CGFloat alpha;
    CGFloat width;
    uint8_t layer;
} KyoTokProfileRainDrop;

typedef struct {
    BOOL active;
    CGFloat x;
    CGFloat y;
    CGFloat life;
    CGFloat maxLife;
    CGFloat maxRadius;
} KyoTokProfileRipple;

typedef struct {
    CGFloat baseX;
    CGFloat baseY;
    CGFloat ampX;
    CGFloat ampY;
    CGFloat freqX;
    CGFloat freqY;
    CGFloat phaseX;
    CGFloat phaseY;
    CGFloat glowPhase;
    CGFloat glowSpeed;
    CGFloat radius;
    uint8_t warmIndex;
} KyoTokProfileFirefly;

typedef struct {
    CGFloat x;
    CGFloat y;
    CGFloat vx;
    CGFloat vy;
    CGFloat life;
    CGFloat maxLife;
    CGFloat radius;
    CGFloat wobblePhase;
    CGFloat wobbleFreq;
    uint8_t colorIndex;
} KyoTokProfileSpark;

typedef struct {
    CGFloat x;
    CGFloat headY;
    CGFloat speed;
    CGFloat fontSize;
    CGFloat alpha;
    uint8_t length;
    uint16_t chars[KYOTOK_PROFILE_MATRIX_TRAIL];
    CFTimeInterval mutateAccum;
} KyoTokProfileMatrixCol;

@interface KyoTokProfileEffectLinkProxy : NSObject
@property (nonatomic, weak) KyoTokProfileEffectView *target;
@end

@interface KyoTokProfileEffectView ()
@property (nonatomic, copy) NSString *activeEffectID;
@property (nonatomic, strong) CADisplayLink *displayLink;
@property (nonatomic, assign) BOOL hostActive;
@property (nonatomic, assign) BOOL initialized;
@property (nonatomic, assign) CGSize lastLayoutSize;
@property (nonatomic, assign) CFTimeInterval lastTimestamp;
@property (nonatomic, assign) CFTimeInterval elapsedTime;
@property (nonatomic, assign) NSUInteger rippleCursor;
- (void)stepWithDisplayLink:(CADisplayLink *)link;
@end

@implementation KyoTokProfileEffectLinkProxy

- (void)tick:(CADisplayLink *)link {
    KyoTokProfileEffectView *target = self.target;
    if (!target) {
        [link invalidate];
        return;
    }
    [target stepWithDisplayLink:link];
}

@end

static inline CGFloat KyoTokEffRandUnit(void) {
    return (CGFloat)arc4random() / (CGFloat)UINT32_MAX;
}

static inline BOOL KyoTokEffShouldAnimate(void) {
    return !UIAccessibilityIsReduceMotionEnabled() &&
           UIApplication.sharedApplication.applicationState == UIApplicationStateActive;
}

static uint16_t KyoTokRandomMatrixChar(void) {
    static const unichar kGlyphs[] = {
        '0', '1', '0', '1', '7', '9', 'A', 'F', 'K', 'Y', 'O', 'T', 'X',
        0x30A2, 0x30A4, 0x30A6, 0x30AA, 0x30AB, 0x30AD, 0x30AF, 0x30B1,
        0x30B5, 0x30B7, 0x30B9, 0x30BB, 0x30BD, 0x30BF, 0x30C1, 0x30C4,
        0x30C6, 0x30C8, 0x30CA, 0x30CB, 0x30CC, 0x30CD, 0x30CE, 0x30CF,
        0x30DE, 0x30DF, 0x30E0, 0x30E1, 0x30E2, 0x30E9, 0x30EA, 0x30EB,
    };
    const uint32_t count = (uint32_t)(sizeof(kGlyphs) / sizeof(kGlyphs[0]));
    return kGlyphs[arc4random_uniform(count)];
}

static void KyoTokDrawCrystalFlake(CGContextRef ctx, CGFloat x, CGFloat y, CGFloat r, CGFloat rot, CGFloat alpha) {
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, x, y);
    CGContextRotateCTM(ctx, rot);
    CGContextSetRGBStrokeColor(ctx, 1.0, 1.0, 1.0, alpha);
    CGContextSetLineWidth(ctx, MAX(0.75, r * 0.24));
    CGContextSetLineCap(ctx, kCGLineCapRound);
    for (int i = 0; i < 3; i++) {
        CGFloat ang = (CGFloat)i * (CGFloat)(M_PI / 3.0);
        CGFloat dx = cos(ang) * r;
        CGFloat dy = sin(ang) * r;
        CGContextMoveToPoint(ctx, -dx, -dy);
        CGContextAddLineToPoint(ctx, dx, dy);
    }
    CGContextStrokePath(ctx);
    CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, alpha * 0.85);
    CGFloat core = r * 0.32;
    CGContextFillEllipseInRect(ctx, CGRectMake(-core, -core, core * 2.0, core * 2.0));
    CGContextRestoreGState(ctx);
}

static void KyoTokDrawAutumnLeaf(CGContextRef ctx, const KyoTokProfileLeaf *leaf, CGFloat alpha) {
    static const CGFloat kColors[6][3] = {
        { 0.96, 0.56, 0.14 }, // warm amber
        { 0.91, 0.38, 0.16 }, // burnt orange
        { 0.84, 0.24, 0.18 }, // autumn crimson
        { 0.96, 0.72, 0.20 }, // golden yellow
        { 0.74, 0.30, 0.14 }, // russet
        { 0.95, 0.46, 0.24 }, // apricot copper
    };
    const CGFloat *c = kColors[leaf->colorIndex % 6];
    CGFloat s = leaf->size;
    CGFloat flipScale = cos(leaf->flipPhase);
    CGFloat sx = (fabs(flipScale) < 0.20) ? (flipScale < 0 ? -0.20 : 0.20) : flipScale;

    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, leaf->x, leaf->y);
    CGContextRotateCTM(ctx, leaf->rot);
    CGContextScaleCTM(ctx, sx, 1.0);

    CGMutablePathRef path = CGPathCreateMutable();
    if (leaf->variant == 0) {
        CGPathMoveToPoint(path, NULL, 0.0, -s * 1.05);
        CGPathAddCurveToPoint(path, NULL, s * 0.72, -s * 0.55, s * 0.76, s * 0.25, 0.0, s * 0.90);
        CGPathAddCurveToPoint(path, NULL, -s * 0.76, s * 0.25, -s * 0.72, -s * 0.55, 0.0, -s * 1.05);
        CGPathCloseSubpath(path);
    } else {
        CGPathMoveToPoint(path, NULL, 0.0, -s * 1.08);
        CGPathAddLineToPoint(path, NULL, s * 0.26, -s * 0.46);
        CGPathAddLineToPoint(path, NULL, s * 0.86, -s * 0.56);
        CGPathAddLineToPoint(path, NULL, s * 0.56, -s * 0.06);
        CGPathAddLineToPoint(path, NULL, s * 0.92, s * 0.24);
        CGPathAddLineToPoint(path, NULL, s * 0.36, s * 0.36);
        CGPathAddLineToPoint(path, NULL, s * 0.24, s * 0.68);
        CGPathAddLineToPoint(path, NULL, 0.0, s * 0.56);
        CGPathAddLineToPoint(path, NULL, -s * 0.24, s * 0.68);
        CGPathAddLineToPoint(path, NULL, -s * 0.36, s * 0.36);
        CGPathAddLineToPoint(path, NULL, -s * 0.92, s * 0.24);
        CGPathAddLineToPoint(path, NULL, -s * 0.56, -s * 0.06);
        CGPathAddLineToPoint(path, NULL, -s * 0.86, -s * 0.56);
        CGPathAddLineToPoint(path, NULL, -s * 0.26, -s * 0.46);
        CGPathCloseSubpath(path);
    }

    CGContextAddPath(ctx, path);
    CGContextSetRGBFillColor(ctx, c[0], c[1], c[2], alpha);
    CGContextFillPath(ctx);

    CGContextAddPath(ctx, path);
    CGContextSetRGBStrokeColor(ctx, MIN(1.0, c[0] + 0.14), MIN(1.0, c[1] + 0.12), MIN(1.0, c[2] + 0.08), alpha * 0.50);
    CGContextSetLineWidth(ctx, 0.6);
    CGContextStrokePath(ctx);

    CGContextSetRGBStrokeColor(ctx, c[0] * 0.58, c[1] * 0.48, c[2] * 0.38, alpha * 0.62);
    CGContextSetLineWidth(ctx, 0.75);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextMoveToPoint(ctx, 0.0, -s * 0.68);
    CGContextAddLineToPoint(ctx, 0.0, s * 1.18);
    CGContextStrokePath(ctx);

    CGPathRelease(path);
    CGContextRestoreGState(ctx);
}

static void KyoTokDrawSakuraPetal(CGContextRef ctx, const KyoTokProfileLeaf *petal, CGFloat alpha) {
    static const CGFloat kSakura[5][3] = {
        { 1.00, 0.78, 0.86 }, // soft blush
        { 1.00, 0.70, 0.80 }, // cherry pink
        { 1.00, 0.86, 0.91 }, // pale rose
        { 0.98, 0.64, 0.76 }, // sakura bloom
        { 1.00, 0.93, 0.95 }, // petal white
    };
    const CGFloat *c = kSakura[petal->colorIndex % 5];
    CGFloat s = petal->size;
    CGFloat flipScale = cos(petal->flipPhase);
    CGFloat sx = (fabs(flipScale) < 0.22) ? (flipScale < 0 ? -0.22 : 0.22) : flipScale;

    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, petal->x, petal->y);
    CGContextRotateCTM(ctx, petal->rot);
    CGContextScaleCTM(ctx, sx, 1.0);

    // Classic notched cherry-blossom petal curve.
    CGMutablePathRef path = CGPathCreateMutable();
    CGPathMoveToPoint(path, NULL, 0.0, s * 0.92);
    CGPathAddCurveToPoint(path, NULL, -s * 0.78, s * 0.34, -s * 0.72, -s * 0.56, -s * 0.22, -s * 0.92);
    CGPathAddLineToPoint(path, NULL, 0.0, -s * 0.64);
    CGPathAddLineToPoint(path, NULL, s * 0.22, -s * 0.92);
    CGPathAddCurveToPoint(path, NULL, s * 0.72, -s * 0.56, s * 0.78, s * 0.34, 0.0, s * 0.92);
    CGPathCloseSubpath(path);

    CGContextAddPath(ctx, path);
    CGContextSetRGBFillColor(ctx, c[0], c[1], c[2], alpha);
    CGContextFillPath(ctx);

    CGContextAddPath(ctx, path);
    CGContextSetRGBStrokeColor(ctx, 1.0, 0.96, 0.98, alpha * 0.55);
    CGContextSetLineWidth(ctx, 0.55);
    CGContextStrokePath(ctx);

    CGPathRelease(path);
    CGContextRestoreGState(ctx);
}

@implementation KyoTokProfileEffectView {
    KyoTokProfileSnowFlake _flakes[KYOTOK_PROFILE_SNOW_COUNT];
    KyoTokProfileLeaf _leaves[KYOTOK_PROFILE_LEAF_COUNT];
    KyoTokProfileLeaf _sakura[KYOTOK_PROFILE_SAKURA_COUNT];
    KyoTokProfileRainDrop _rain[KYOTOK_PROFILE_RAIN_COUNT];
    KyoTokProfileRipple _ripples[KYOTOK_PROFILE_RIPPLE_COUNT];
    KyoTokProfileFirefly _fireflies[KYOTOK_PROFILE_FIREFLY_COUNT];
    KyoTokProfileSpark _sparks[KYOTOK_PROFILE_SPARK_COUNT];
    KyoTokProfileMatrixCol _matrix[KYOTOK_PROFILE_MATRIX_COLS];
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.opaque = NO;
    self.backgroundColor = [UIColor clearColor];
    self.userInteractionEnabled = NO;
    self.clipsToBounds = YES;
    self.activeEffectID = [KyoTokSettings selectedProfileEffectID];
    self.hidden = [self.activeEffectID isEqualToString:@"none"];

    KyoTokProfileEffectLinkProxy *proxy = [KyoTokProfileEffectLinkProxy new];
    proxy.target = self;
    _displayLink = [CADisplayLink displayLinkWithTarget:proxy selector:@selector(tick:)];
    _displayLink.preferredFrameRateRange = CAFrameRateRangeMake(30, 60, 60);
    _displayLink.paused = YES;
    [_displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];

    NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
    [nc addObserver:self
           selector:@selector(handleSettingsChanged:)
               name:KyoTokSettingsDidChangeNotification
             object:nil];
    [nc addObserver:self
           selector:@selector(updateRunningState)
               name:UIApplicationDidEnterBackgroundNotification
             object:nil];
    [nc addObserver:self
           selector:@selector(updateRunningState)
               name:UIApplicationDidBecomeActiveNotification
             object:nil];
    return self;
}

- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [_displayLink invalidate];
}

- (void)handleSettingsChanged:(NSNotification *)note {
    NSString *key = note.userInfo[KyoTokChangedSettingKey];
    if ([key isEqualToString:@"profile_effect"] || [key isEqualToString:@"__reset__"]) {
        [self setEffectID:[KyoTokSettings selectedProfileEffectID]];
    }
}

- (void)setEffectID:(NSString *)effectID {
    NSString *normalized = effectID.length ? effectID : @"none";
    BOOL changed = ![normalized isEqualToString:self.activeEffectID];
    self.activeEffectID = normalized;
    self.hidden = [normalized isEqualToString:@"none"];
    if (changed) {
        self.initialized = NO;
        [self ensureInitializedForSize:self.bounds.size];
        [self setNeedsDisplay];
    }
    [self updateRunningState];
}

- (void)setAnimating:(BOOL)animating {
    self.hostActive = animating;
    [self updateRunningState];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self updateRunningState];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize sz = self.bounds.size;
    if (fabs(sz.width - self.lastLayoutSize.width) > 4.0 ||
        fabs(sz.height - self.lastLayoutSize.height) > 4.0) {
        self.lastLayoutSize = sz;
        self.initialized = NO;
        [self ensureInitializedForSize:sz];
    }
}

- (void)updateRunningState {
    BOOL shouldRun = self.hostActive &&
                     self.window != nil &&
                     !self.hidden &&
                     ![self.activeEffectID isEqualToString:@"none"] &&
                     KyoTokEffShouldAnimate();
    if (shouldRun) {
        self.lastTimestamp = 0.0;
        [self ensureInitializedForSize:self.bounds.size];
    }
    self.displayLink.paused = !shouldRun;
}

- (void)resetFlake:(KyoTokProfileSnowFlake *)f size:(CGSize)size randomY:(BOOL)randomY {
    CGFloat r = KyoTokEffRandUnit();
    if (r < 0.45) {
        f->layer = 0;
        f->radius = 1.0 + KyoTokEffRandUnit() * 0.7;
        f->vy = 18.0 + KyoTokEffRandUnit() * 12.0;
        f->alpha = 0.28 + KyoTokEffRandUnit() * 0.20;
        f->swayAmp = 6.0 + KyoTokEffRandUnit() * 5.0;
        f->swayFreq = 0.65 + KyoTokEffRandUnit() * 0.45;
    } else if (r < 0.82) {
        f->layer = 1;
        f->radius = 1.9 + KyoTokEffRandUnit() * 0.9;
        f->vy = 28.0 + KyoTokEffRandUnit() * 16.0;
        f->alpha = 0.50 + KyoTokEffRandUnit() * 0.22;
        f->swayAmp = 10.0 + KyoTokEffRandUnit() * 7.0;
        f->swayFreq = 0.80 + KyoTokEffRandUnit() * 0.55;
    } else {
        f->layer = 2;
        f->radius = 3.2 + KyoTokEffRandUnit() * 1.4;
        f->vy = 38.0 + KyoTokEffRandUnit() * 18.0;
        f->alpha = 0.68 + KyoTokEffRandUnit() * 0.20;
        f->swayAmp = 13.0 + KyoTokEffRandUnit() * 9.0;
        f->swayFreq = 0.95 + KyoTokEffRandUnit() * 0.55;
    }
    f->x = KyoTokEffRandUnit() * size.width;
    f->y = randomY ? (KyoTokEffRandUnit() * size.height) : (-f->radius * 2.0 - KyoTokEffRandUnit() * 24.0);
    f->phase = KyoTokEffRandUnit() * (CGFloat)(M_PI * 2.0);
    f->rot = KyoTokEffRandUnit() * (CGFloat)(M_PI * 2.0);
    f->rotSpeed = (KyoTokEffRandUnit() - 0.5) * 1.4;
}

- (void)resetLeaf:(KyoTokProfileLeaf *)leaf size:(CGSize)size randomY:(BOOL)randomY isSakura:(BOOL)isSakura {
    CGFloat depth = KyoTokEffRandUnit();
    leaf->size = isSakura ? (4.0 + depth * 3.8) : (4.6 + depth * 4.4);
    leaf->vy = isSakura ? (20.0 + depth * 22.0 + KyoTokEffRandUnit() * 6.0)
                        : (24.0 + depth * 28.0 + KyoTokEffRandUnit() * 8.0);
    leaf->alpha = isSakura ? (0.44 + depth * 0.44) : (0.42 + depth * 0.44);
    leaf->swayAmp = isSakura ? (18.0 + KyoTokEffRandUnit() * 20.0) : (14.0 + KyoTokEffRandUnit() * 18.0);
    leaf->swayFreq = isSakura ? (0.60 + KyoTokEffRandUnit() * 0.60) : (0.55 + KyoTokEffRandUnit() * 0.65);
    leaf->x = KyoTokEffRandUnit() * size.width;
    leaf->y = randomY ? (KyoTokEffRandUnit() * size.height) : (-leaf->size * 2.5 - KyoTokEffRandUnit() * 38.0);
    leaf->phase = KyoTokEffRandUnit() * (CGFloat)(M_PI * 2.0);
    leaf->rot = KyoTokEffRandUnit() * (CGFloat)(M_PI * 2.0);
    leaf->rotSpeed = (KyoTokEffRandUnit() - 0.5) * (isSakura ? 2.5 : 2.2);
    leaf->flipPhase = KyoTokEffRandUnit() * (CGFloat)(M_PI * 2.0);
    leaf->flipSpeed = 1.2 + KyoTokEffRandUnit() * 1.8;
    leaf->colorIndex = (uint8_t)arc4random_uniform(isSakura ? 5 : 6);
    leaf->variant = (uint8_t)arc4random_uniform(2);
}

- (void)resetRainDrop:(KyoTokProfileRainDrop *)d size:(CGSize)size randomY:(BOOL)randomY {
    BOOL near = (KyoTokEffRandUnit() > 0.55);
    d->layer = near ? 1 : 0;
    d->vy = near ? (460.0 + KyoTokEffRandUnit() * 180.0) : (320.0 + KyoTokEffRandUnit() * 120.0);
    d->length = near ? (18.0 + KyoTokEffRandUnit() * 12.0) : (11.0 + KyoTokEffRandUnit() * 8.0);
    d->alpha = near ? (0.36 + KyoTokEffRandUnit() * 0.22) : (0.18 + KyoTokEffRandUnit() * 0.14);
    d->width = near ? 1.15 : 0.75;
    d->x = KyoTokEffRandUnit() * (size.width + 120.0);
    d->y = randomY ? (KyoTokEffRandUnit() * size.height) : (-d->length - KyoTokEffRandUnit() * 48.0);
}

- (void)spawnRippleAtX:(CGFloat)x y:(CGFloat)y {
    KyoTokProfileRipple *r = &_ripples[self.rippleCursor % KYOTOK_PROFILE_RIPPLE_COUNT];
    self.rippleCursor = (self.rippleCursor + 1) % KYOTOK_PROFILE_RIPPLE_COUNT;
    r->active = YES;
    r->x = x;
    r->y = y;
    r->maxLife = 0.55 + KyoTokEffRandUnit() * 0.30;
    r->life = r->maxLife;
    r->maxRadius = 10.0 + KyoTokEffRandUnit() * 8.0;
}

- (void)resetFirefly:(KyoTokProfileFirefly *)f size:(CGSize)size {
    f->baseX = 16.0 + KyoTokEffRandUnit() * MAX(20.0, size.width - 32.0);
    f->baseY = 24.0 + KyoTokEffRandUnit() * MAX(40.0, size.height - 96.0);
    f->ampX = 16.0 + KyoTokEffRandUnit() * 28.0;
    f->ampY = 12.0 + KyoTokEffRandUnit() * 22.0;
    f->freqX = 0.28 + KyoTokEffRandUnit() * 0.34;
    f->freqY = 0.22 + KyoTokEffRandUnit() * 0.30;
    f->phaseX = KyoTokEffRandUnit() * (CGFloat)(M_PI * 2.0);
    f->phaseY = KyoTokEffRandUnit() * (CGFloat)(M_PI * 2.0);
    f->glowPhase = KyoTokEffRandUnit() * (CGFloat)(M_PI * 2.0);
    f->glowSpeed = 0.9 + KyoTokEffRandUnit() * 1.3;
    f->radius = 1.6 + KyoTokEffRandUnit() * 1.6;
    f->warmIndex = (uint8_t)arc4random_uniform(3);
}

- (void)resetSpark:(KyoTokProfileSpark *)s size:(CGSize)size randomY:(BOOL)randomY {
    s->x = KyoTokEffRandUnit() * size.width;
    s->y = randomY ? (KyoTokEffRandUnit() * size.height) : (size.height - 16.0 + KyoTokEffRandUnit() * 34.0);
    s->vx = (KyoTokEffRandUnit() - 0.5) * 32.0;
    s->vy = -(52.0 + KyoTokEffRandUnit() * 88.0);
    s->maxLife = 1.6 + KyoTokEffRandUnit() * 2.2;
    s->life = randomY ? (KyoTokEffRandUnit() * s->maxLife) : s->maxLife;
    s->radius = 1.2 + KyoTokEffRandUnit() * 1.8;
    s->wobblePhase = KyoTokEffRandUnit() * (CGFloat)(M_PI * 2.0);
    s->wobbleFreq = 2.0 + KyoTokEffRandUnit() * 2.8;
    s->colorIndex = (uint8_t)arc4random_uniform(4);
}

- (void)resetMatrixCol:(KyoTokProfileMatrixCol *)col index:(NSUInteger)idx size:(CGSize)size randomY:(BOOL)randomY {
    CGFloat spacing = size.width / (CGFloat)KYOTOK_PROFILE_MATRIX_COLS;
    col->x = spacing * (CGFloat)idx + spacing * 0.5;
    col->fontSize = 11.0 + (idx % 3) * 1.5;
    col->speed = 62.0 + KyoTokEffRandUnit() * 92.0;
    col->length = (uint8_t)(8 + arc4random_uniform(KYOTOK_PROFILE_MATRIX_TRAIL - 7));
    col->alpha = 0.30 + KyoTokEffRandUnit() * 0.32;
    col->headY = randomY ? (KyoTokEffRandUnit() * (size.height + 160.0) - 80.0) : (-KyoTokEffRandUnit() * 140.0);
    col->mutateAccum = 0.0;
    for (NSUInteger k = 0; k < KYOTOK_PROFILE_MATRIX_TRAIL; k++) {
        col->chars[k] = KyoTokRandomMatrixChar();
    }
}

- (void)ensureInitializedForSize:(CGSize)size {
    if (self.initialized || size.width < 20.0 || size.height < 40.0) return;
    self.initialized = YES;
    for (NSUInteger i = 0; i < KYOTOK_PROFILE_SNOW_COUNT; i++) {
        [self resetFlake:&_flakes[i] size:size randomY:YES];
    }
    for (NSUInteger i = 0; i < KYOTOK_PROFILE_LEAF_COUNT; i++) {
        [self resetLeaf:&_leaves[i] size:size randomY:YES isSakura:NO];
    }
    for (NSUInteger i = 0; i < KYOTOK_PROFILE_SAKURA_COUNT; i++) {
        [self resetLeaf:&_sakura[i] size:size randomY:YES isSakura:YES];
    }
    for (NSUInteger i = 0; i < KYOTOK_PROFILE_RAIN_COUNT; i++) {
        [self resetRainDrop:&_rain[i] size:size randomY:YES];
    }
    memset(_ripples, 0, sizeof(_ripples));
    for (NSUInteger i = 0; i < KYOTOK_PROFILE_FIREFLY_COUNT; i++) {
        [self resetFirefly:&_fireflies[i] size:size];
    }
    for (NSUInteger i = 0; i < KYOTOK_PROFILE_SPARK_COUNT; i++) {
        [self resetSpark:&_sparks[i] size:size randomY:YES];
    }
    for (NSUInteger i = 0; i < KYOTOK_PROFILE_MATRIX_COLS; i++) {
        [self resetMatrixCol:&_matrix[i] index:i size:size randomY:YES];
    }
}

- (void)stepWithDisplayLink:(CADisplayLink *)link {
    CGSize size = self.bounds.size;
    if (size.width < 20.0 || size.height < 40.0) return;
    [self ensureInitializedForSize:size];

    CFTimeInterval ts = link.timestamp;
    CGFloat dt = (self.lastTimestamp > 0.0) ? (CGFloat)(ts - self.lastTimestamp) : (1.0 / 60.0);
    self.lastTimestamp = ts;
    dt = fmin(fmax(dt, 0.001), 0.05);
    self.elapsedTime += dt;

    NSString *eff = self.activeEffectID;
    if ([eff isEqualToString:@"snow"]) {
        for (NSUInteger i = 0; i < KYOTOK_PROFILE_SNOW_COUNT; i++) {
            KyoTokProfileSnowFlake *f = &_flakes[i];
            f->x += sin(self.elapsedTime * f->swayFreq + f->phase) * f->swayAmp * dt;
            f->y += f->vy * dt;
            f->rot += f->rotSpeed * dt;
            if (f->x < -12.0) f->x += size.width + 24.0;
            if (f->x > size.width + 12.0) f->x -= size.width + 24.0;
            if (f->y > size.height + 16.0) [self resetFlake:f size:size randomY:NO];
        }
    } else if ([eff isEqualToString:@"leaves"]) {
        for (NSUInteger i = 0; i < KYOTOK_PROFILE_LEAF_COUNT; i++) {
            KyoTokProfileLeaf *l = &_leaves[i];
            l->x += (sin(self.elapsedTime * l->swayFreq + l->phase) * l->swayAmp + 6.0) * dt;
            l->y += l->vy * dt;
            l->rot += l->rotSpeed * dt;
            l->flipPhase += l->flipSpeed * dt;
            if (l->x < -20.0) l->x += size.width + 40.0;
            if (l->x > size.width + 20.0) l->x -= size.width + 40.0;
            if (l->y > size.height + 24.0) [self resetLeaf:l size:size randomY:NO isSakura:NO];
        }
    } else if ([eff isEqualToString:@"sakura"]) {
        for (NSUInteger i = 0; i < KYOTOK_PROFILE_SAKURA_COUNT; i++) {
            KyoTokProfileLeaf *p = &_sakura[i];
            p->x += (sin(self.elapsedTime * p->swayFreq + p->phase) * p->swayAmp + 10.0) * dt;
            p->y += p->vy * dt;
            p->rot += p->rotSpeed * dt;
            p->flipPhase += p->flipSpeed * dt;
            if (p->x < -20.0) p->x += size.width + 40.0;
            if (p->x > size.width + 20.0) p->x -= size.width + 40.0;
            if (p->y > size.height + 24.0) [self resetLeaf:p size:size randomY:NO isSakura:YES];
        }
    } else if ([eff isEqualToString:@"rain"]) {
        for (NSUInteger i = 0; i < KYOTOK_PROFILE_RAIN_COUNT; i++) {
            KyoTokProfileRainDrop *d = &_rain[i];
            d->x -= d->vy * 0.16 * dt;
            d->y += d->vy * dt;
            if (d->y > size.height + 24.0 || d->x < -40.0) {
                if (d->layer == 1 && arc4random_uniform(7) == 0 && d->x > 12.0 && d->x < size.width - 12.0) {
                    CGFloat ry = size.height * (0.68 + KyoTokEffRandUnit() * 0.22);
                    [self spawnRippleAtX:d->x y:ry];
                }
                [self resetRainDrop:d size:size randomY:NO];
            }
        }
        for (NSUInteger i = 0; i < KYOTOK_PROFILE_RIPPLE_COUNT; i++) {
            KyoTokProfileRipple *r = &_ripples[i];
            if (!r->active) continue;
            r->life -= dt;
            if (r->life <= 0.0) r->active = NO;
        }
    } else if ([eff isEqualToString:@"fireflies"]) {
        for (NSUInteger i = 0; i < KYOTOK_PROFILE_FIREFLY_COUNT; i++) {
            _fireflies[i].glowPhase += _fireflies[i].glowSpeed * dt;
        }
    } else if ([eff isEqualToString:@"sparks"]) {
        for (NSUInteger i = 0; i < KYOTOK_PROFILE_SPARK_COUNT; i++) {
            KyoTokProfileSpark *s = &_sparks[i];
            s->life -= dt;
            s->x += (s->vx + sin(self.elapsedTime * s->wobbleFreq + s->wobblePhase) * 26.0) * dt;
            s->y += s->vy * dt;
            if (s->life <= 0.0 || s->y < -20.0 || s->x < -24.0 || s->x > size.width + 24.0) {
                [self resetSpark:s size:size randomY:NO];
            }
        }
    } else if ([eff isEqualToString:@"matrix"]) {
        for (NSUInteger i = 0; i < KYOTOK_PROFILE_MATRIX_COLS; i++) {
            KyoTokProfileMatrixCol *col = &_matrix[i];
            col->headY += col->speed * dt;
            col->mutateAccum += dt;
            if (col->mutateAccum > 0.11) {
                col->mutateAccum = 0.0;
                NSUInteger idx = arc4random_uniform(col->length);
                col->chars[idx] = KyoTokRandomMatrixChar();
            }
            CGFloat trailH = (CGFloat)col->length * (col->fontSize * 1.18);
            if (col->headY - trailH > size.height + 24.0) {
                [self resetMatrixCol:col index:i size:size randomY:NO];
            }
        }
    }

    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect {
    if (!self.initialized || [self.activeEffectID isEqualToString:@"none"]) return;
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;
    CGSize size = self.bounds.size;
    CGFloat maxH = MAX(1.0, size.height);
    NSString *eff = self.activeEffectID;

    if ([eff isEqualToString:@"snow"]) {
        for (NSUInteger i = 0; i < KYOTOK_PROFILE_SNOW_COUNT; i++) {
            KyoTokProfileSnowFlake f = _flakes[i];
            CGFloat fadeTop = fmin(fmax((f.y + 8.0) / 36.0, 0.0), 1.0);
            CGFloat fadeBot = fmin(fmax((maxH - f.y) / 96.0, 0.0), 1.0);
            CGFloat alpha = f.alpha * fadeTop * fadeBot;
            if (alpha <= 0.01) continue;
            if (f.layer == 2) {
                KyoTokDrawCrystalFlake(ctx, f.x, f.y, f.radius, f.rot, alpha);
            } else {
                CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, alpha);
                CGContextFillEllipseInRect(ctx, CGRectMake(f.x - f.radius, f.y - f.radius, f.radius * 2.0, f.radius * 2.0));
            }
        }
    } else if ([eff isEqualToString:@"leaves"]) {
        for (NSUInteger i = 0; i < KYOTOK_PROFILE_LEAF_COUNT; i++) {
            KyoTokProfileLeaf l = _leaves[i];
            CGFloat fadeTop = fmin(fmax((l.y + 12.0) / 38.0, 0.0), 1.0);
            CGFloat fadeBot = fmin(fmax((maxH - l.y) / 110.0, 0.0), 1.0);
            CGFloat alpha = l.alpha * fadeTop * fadeBot;
            if (alpha <= 0.01) continue;
            KyoTokDrawAutumnLeaf(ctx, &l, alpha);
        }
    } else if ([eff isEqualToString:@"sakura"]) {
        for (NSUInteger i = 0; i < KYOTOK_PROFILE_SAKURA_COUNT; i++) {
            KyoTokProfileLeaf p = _sakura[i];
            CGFloat fadeTop = fmin(fmax((p.y + 12.0) / 36.0, 0.0), 1.0);
            CGFloat fadeBot = fmin(fmax((maxH - p.y) / 105.0, 0.0), 1.0);
            CGFloat alpha = p.alpha * fadeTop * fadeBot;
            if (alpha <= 0.01) continue;
            KyoTokDrawSakuraPetal(ctx, &p, alpha);
        }
    } else if ([eff isEqualToString:@"rain"]) {
        CGContextSetLineCap(ctx, kCGLineCapRound);
        for (NSUInteger i = 0; i < KYOTOK_PROFILE_RAIN_COUNT; i++) {
            KyoTokProfileRainDrop d = _rain[i];
            CGFloat fadeTop = fmin(fmax((d.y + 12.0) / 48.0, 0.0), 1.0);
            CGFloat fadeBot = fmin(fmax((maxH - d.y) / 96.0, 0.0), 1.0);
            CGFloat alpha = d.alpha * fadeTop * fadeBot;
            if (alpha <= 0.01) continue;
            CGFloat dx = -d.length * 0.16;
            CGContextSetRGBStrokeColor(ctx, 0.78, 0.88, 1.0, alpha);
            CGContextSetLineWidth(ctx, d.width);
            CGContextMoveToPoint(ctx, d.x, d.y);
            CGContextAddLineToPoint(ctx, d.x + dx, d.y + d.length);
            CGContextStrokePath(ctx);
        }
        for (NSUInteger i = 0; i < KYOTOK_PROFILE_RIPPLE_COUNT; i++) {
            KyoTokProfileRipple r = _ripples[i];
            if (!r.active) continue;
            CGFloat t = 1.0 - fmin(fmax(r.life / r.maxLife, 0.0), 1.0);
            CGFloat rad = 2.0 + t * r.maxRadius;
            CGFloat alpha = 0.24 * (1.0 - t);
            CGContextSetRGBStrokeColor(ctx, 0.82, 0.90, 1.0, alpha);
            CGContextSetLineWidth(ctx, 0.8);
            CGContextStrokeEllipseInRect(ctx, CGRectMake(r.x - rad, r.y - rad * 0.34, rad * 2.0, rad * 0.68));
        }
    } else if ([eff isEqualToString:@"fireflies"]) {
        static const CGFloat kFireflyColors[3][3] = {
            { 1.00, 0.90, 0.48 }, // warm gold
            { 0.90, 0.98, 0.56 }, // soft lime-gold
            { 1.00, 0.80, 0.40 }, // warm amber
        };
        for (NSUInteger i = 0; i < KYOTOK_PROFILE_FIREFLY_COUNT; i++) {
            KyoTokProfileFirefly f = _fireflies[i];
            CGFloat x = f.baseX + sin(self.elapsedTime * f.freqX + f.phaseX) * f.ampX;
            CGFloat y = f.baseY + cos(self.elapsedTime * f.freqY + f.phaseY) * f.ampY;
            CGFloat pulse = 0.22 + 0.78 * (0.5 + 0.5 * sin(f.glowPhase));
            const CGFloat *c = kFireflyColors[f.warmIndex % 3];

            // Single luminous point with smooth Gaussian shadow glow (no stacked concentric rings).
            CGContextSaveGState(ctx);
            UIColor *glowColor = [UIColor colorWithRed:c[0] green:c[1] blue:c[2] alpha:0.92 * pulse];
            CGContextSetShadowWithColor(ctx, CGSizeZero, f.radius * (3.6 + 2.2 * pulse), glowColor.CGColor);
            CGContextSetRGBFillColor(ctx, 1.0, 0.98, 0.86, 0.90 * pulse);
            CGFloat rDot = MAX(1.2, f.radius * 0.95);
            CGContextFillEllipseInRect(ctx, CGRectMake(x - rDot, y - rDot, rDot * 2.0, rDot * 2.0));
            CGContextRestoreGState(ctx);
        }
    } else if ([eff isEqualToString:@"sparks"]) {
        static const CGFloat kSparkColors[4][3] = {
            { 1.00, 0.44, 0.14 }, // ember orange
            { 1.00, 0.68, 0.18 }, // bright amber
            { 1.00, 0.86, 0.42 }, // golden spark
            { 0.96, 0.28, 0.14 }, // crimson coal
        };
        CGContextSetLineCap(ctx, kCGLineCapRound);
        for (NSUInteger i = 0; i < KYOTOK_PROFILE_SPARK_COUNT; i++) {
            KyoTokProfileSpark s = _sparks[i];
            CGFloat lifeFrac = fmin(fmax(s.life / s.maxLife, 0.0), 1.0);
            CGFloat fadeIn = fmin(1.0, (1.0 - lifeFrac) * 6.0);
            CGFloat flicker = 0.72 + 0.28 * sin(self.elapsedTime * 14.0 + s.wobblePhase);
            CGFloat alpha = lifeFrac * fadeIn * flicker * 0.85;
            if (alpha <= 0.02) continue;
            const CGFloat *c = kSparkColors[s.colorIndex % 4];

            CGFloat tailLen = 5.0 + (1.0 - lifeFrac) * 6.0;
            CGFloat glowR = s.radius * 2.6;
            CGContextSetRGBFillColor(ctx, c[0], c[1], c[2], alpha * 0.24);
            CGContextFillEllipseInRect(ctx, CGRectMake(s.x - glowR, s.y - glowR, glowR * 2.0, glowR * 2.0));

            CGContextSetRGBStrokeColor(ctx, c[0], c[1], c[2], alpha * 0.70);
            CGContextSetLineWidth(ctx, MAX(0.8, s.radius * 0.9));
            CGContextMoveToPoint(ctx, s.x, s.y);
            CGContextAddLineToPoint(ctx, s.x - s.vx * 0.04, s.y + tailLen);
            CGContextStrokePath(ctx);

            CGContextSetRGBFillColor(ctx, 1.0, 0.95, 0.75, alpha);
            CGContextFillEllipseInRect(ctx, CGRectMake(s.x - s.radius * 0.75, s.y - s.radius * 0.75, s.radius * 1.5, s.radius * 1.5));
        }
    } else if ([eff isEqualToString:@"matrix"]) {
        for (NSUInteger i = 0; i < KYOTOK_PROFILE_MATRIX_COLS; i++) {
            KyoTokProfileMatrixCol col = _matrix[i];
            CGFloat stepY = col.fontSize * 1.18;
            UIFont *font = [UIFont monospacedSystemFontOfSize:col.fontSize weight:UIFontWeightSemibold];
            for (NSUInteger k = 0; k < col.length; k++) {
                CGFloat gy = col.headY - (CGFloat)k * stepY;
                if (gy < -20.0 || gy > maxH + 20.0) continue;
                CGFloat fadeTop = fmin(fmax((gy + 10.0) / 40.0, 0.0), 1.0);
                CGFloat fadeBot = fmin(fmax((maxH - gy) / 100.0, 0.0), 1.0);
                CGFloat trailFrac = 1.0 - (CGFloat)k / (CGFloat)col.length;
                CGFloat alpha = col.alpha * trailFrac * fadeTop * fadeBot;
                if (alpha <= 0.02) continue;

                unichar ch = col.chars[k];
                NSString *glyph = [NSString stringWithCharacters:&ch length:1];
                UIColor *color = (k == 0)
                    ? [UIColor colorWithRed:0.86 green:1.0 blue:0.88 alpha:MIN(0.88, alpha * 1.8)]
                    : [UIColor colorWithRed:0.12 green:0.92 blue:0.38 alpha:alpha];
                NSDictionary *attrs = @{
                    NSFontAttributeName: font,
                    NSForegroundColorAttributeName: color,
                };
                CGSize sz = [glyph sizeWithAttributes:attrs];
                [glyph drawAtPoint:CGPointMake(col.x - sz.width * 0.5, gy - sz.height * 0.5)
                    withAttributes:attrs];
            }
        }
    }
}

@end

static const void *KyoTokProfileEffectViewKey = &KyoTokProfileEffectViewKey;

void KyoTokAttachProfileEffectToVC(UIViewController *vc) {
    if (!vc || !vc.isViewLoaded) return;
    UIView *root = vc.view;
    KyoTokProfileEffectView *eff = objc_getAssociatedObject(vc, KyoTokProfileEffectViewKey);
    if (!eff) {
        eff = [[KyoTokProfileEffectView alloc] initWithFrame:root.bounds];
        eff.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        objc_setAssociatedObject(vc, KyoTokProfileEffectViewKey, eff, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (eff.superview != root) {
        [root addSubview:eff];
    }
    eff.frame = root.bounds;
    [root bringSubviewToFront:eff];
    [eff setEffectID:[KyoTokSettings selectedProfileEffectID]];
}

void KyoTokLayoutProfileEffectInVC(UIViewController *vc) {
    if (!vc || !vc.isViewLoaded) return;
    KyoTokProfileEffectView *eff = objc_getAssociatedObject(vc, KyoTokProfileEffectViewKey);
    if (!eff) return;
    UIView *root = vc.view;
    if (eff.superview != root) {
        [root addSubview:eff];
    }
    if (!CGRectEqualToRect(eff.frame, root.bounds)) {
        eff.frame = root.bounds;
    }
    [root bringSubviewToFront:eff];
}

void KyoTokSetProfileEffectActiveForVC(UIViewController *vc, BOOL active) {
    if (!vc) return;
    KyoTokProfileEffectView *eff = objc_getAssociatedObject(vc, KyoTokProfileEffectViewKey);
    if (!eff && active) {
        KyoTokAttachProfileEffectToVC(vc);
        eff = objc_getAssociatedObject(vc, KyoTokProfileEffectViewKey);
    }
    [eff setEffectID:[KyoTokSettings selectedProfileEffectID]];
    [eff setAnimating:active];
}
