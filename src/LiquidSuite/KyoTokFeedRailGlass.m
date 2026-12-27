#import "KyoTokLiquidSuitePrivate.h"

static const void *KyoTokRailGlassPillKey = &KyoTokRailGlassPillKey;
static const void *KyoTokRailGlassRimKey = &KyoTokRailGlassRimKey;
static const void *KyoTokRailGlassRimImageViewKey = &KyoTokRailGlassRimImageViewKey;
static const void *KyoTokRailGlassTintKey = &KyoTokRailGlassTintKey;
static const void *KyoTokRailGlassActiveKey = &KyoTokRailGlassActiveKey;
static const void *KyoTokRailForcedActiveKey = &KyoTokRailForcedActiveKey;
static const void *KyoTokRailForcedUntilKey = &KyoTokRailForcedUntilKey;
static const void *KyoTokRailForcedFavKey = &KyoTokRailForcedFavKey;
static const void *KyoTokRailAppliedBaseTintKey = &KyoTokRailAppliedBaseTintKey;
static const void *KyoTokRailPressAnimatorKey = &KyoTokRailPressAnimatorKey;

static UIColor *KyoTokFeedRailBaseTintColor(void) {
    NSString *tintID = [KyoTokSettings tabGlassTintID];
    double alpha = [KyoTokSettings tabGlassTintAlpha];
    if (tintID.length > 0 && ![tintID isEqualToString:@"none"] && alpha > 0.01) {
        KyoTokAccentOption *opt = [KyoTokSettings accentForID:tintID];
        if (opt) {
            // Mix a tiny bit of white lift with the tab bar glass tint so it stays luminous & juicy.
            CGFloat r = MIN(1.0, opt.red * 0.85 + 0.15);
            CGFloat g = MIN(1.0, opt.green * 0.85 + 0.15);
            CGFloat b = MIN(1.0, opt.blue * 0.85 + 0.15);
            return [UIColor colorWithRed:r green:g blue:b alpha:MIN(0.45, alpha + 0.08)];
        }
    }
    return nil;
}

static BOOL KyoTokIsOverlayAnimationView(UIView *view) {
    if (!view) return NO;
    NSString *cn = NSStringFromClass([view class]);
    return ([cn rangeOfString:@"Lottie" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [cn hasPrefix:@"LOT"] ||
            [cn containsString:@"FavoriteAnimationNativeView"] ||
            [cn containsString:@"LikeAnimationNativeView"]);
}

static UIColor *KyoTokRubyLikeTint(void) {
    return [UIColor colorWithRed:1.0 green:0.08 blue:0.26 alpha:1.0];
}

static UIColor *KyoTokGoldFavoriteTint(void) {
    return [UIColor colorWithRed:1.0 green:0.72 blue:0.0 alpha:1.0];
}

static CFTimeInterval KyoTokLastRailInteractionTime = 0.0;

void KyoTokNotifyFeedRailInteraction(void) {
    KyoTokLastRailInteractionTime = CACurrentMediaTime();
}

static UISpringTimingParameters *KyoTokRailSpring(CGFloat dampingRatio, CGFloat response) {
    CGFloat omega = (CGFloat)(2.0 * M_PI) / MAX(response, 0.04);
    CGFloat stiffness = omega * omega;
    CGFloat damping = 2.0 * dampingRatio * omega;
    return [[UISpringTimingParameters alloc] initWithMass:1.0
                                                stiffness:stiffness
                                                  damping:damping
                                          initialVelocity:CGVectorMake(0.0, 0.0)];
}

static BOOL KyoTokViewOrAncestorMatches(UIView *view, NSArray<NSString *> *tokens, NSInteger maxDepth) {
    UIView *cur = view;
    for (NSInteger i = 0; i < maxDepth && cur; i++) {
        NSString *cn = NSStringFromClass([cur class]);
        for (NSString *tok in tokens) {
            if ([cn rangeOfString:tok options:NSCaseInsensitiveSearch].location != NSNotFound) {
                return YES;
            }
        }
        cur = cur.superview;
    }
    return NO;
}

static UIColor *KyoTokNormalizeActiveGlassTint(CGFloat r, CGFloat g, CGFloat b) {
    // Liked red/pink/coral heart -> vivid luminous Apple ruby crystal glass.
    if (r > 0.60 && (r - g) > 0.22 && b < 0.58) {
        return [UIColor colorWithRed:1.0 green:0.08 blue:0.26 alpha:1.0];
    }
    // Saved yellow/amber/gold bookmark -> rich luminous Apple liquid gold glass.
    if (r > 0.65 && g > 0.48 && (r - b) > 0.26) {
        return [UIColor colorWithRed:1.0 green:0.72 blue:0.0 alpha:1.0];
    }
    return [UIColor colorWithRed:r green:g blue:b alpha:1.0];
}

static UIColor *KyoTokDetectIconActiveTint(UIImageView *origIV) {
    UIImage *img = origIV.image;
    if (!img || !img.CGImage) return nil;
    // Downsample to 8x8 RGBA (~0.025 ms) to detect active chromatic icons (red heart, gold bookmark)
    // vs white/monochrome inactive icons without losing thin strokes.
    unsigned char buf[8 * 8 * 4] = {0};
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(buf, 8, 8, 8, 32, cs,
                                             kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(cs);
    if (ctx) {
        CGContextDrawImage(ctx, CGRectMake(0, 0, 8, 8), img.CGImage);
        CGContextRelease(ctx);

        NSInteger sumR = 0, sumG = 0, sumB = 0, chromaCount = 0;
        for (int i = 0; i < 64; i++) {
            unsigned char a = buf[i * 4 + 3];
            if (a < 32) continue;
            int r = MIN(255, (buf[i * 4 + 0] * 255) / a);
            int g = MIN(255, (buf[i * 4 + 1] * 255) / a);
            int b = MIN(255, (buf[i * 4 + 2] * 255) / a);
            int mx = MAX(r, MAX(g, b));
            int mn = MIN(r, MIN(g, b));
            if (mx - mn > 50) {
                sumR += r;
                sumG += g;
                sumB += b;
                chromaCount++;
            }
        }
        if (chromaCount >= 2) {
            CGFloat avgR = (CGFloat)sumR / (chromaCount * 255.0);
            CGFloat avgG = (CGFloat)sumG / (chromaCount * 255.0);
            CGFloat avgB = (CGFloat)sumB / (chromaCount * 255.0);
            return KyoTokNormalizeActiveGlassTint(avgR, avgG, avgB);
        }
    }
    if (img.renderingMode == UIImageRenderingModeAlwaysTemplate && origIV.tintColor) {
        CGFloat r = 0, g = 0, b = 0, a = 0;
        if ([origIV.tintColor getRed:&r green:&g blue:&b alpha:&a] && a > 0.2) {
            CGFloat mx = MAX(r, MAX(g, b));
            CGFloat mn = MIN(r, MIN(g, b));
            if (mx - mn > 0.22) {
                return KyoTokNormalizeActiveGlassTint(r, g, b);
            }
        }
    }
    return nil;
}

static NSCache<NSString *, UIImage *> *KyoTokGlassRimCache(void) {
    static NSCache<NSString *, UIImage *> *cache;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cache = [[NSCache alloc] init];
        cache.countLimit = 48;
    });
    return cache;
}

// Physically inspired 6-layer Liquid Glass silhouette optics cached at native screen scale:
//  1. Inner dark refractive meniscus (gives real thick convex glass depth)
//  2. Continuous Fresnel crystal perimeter outline (crisp legibility on dark video without milky center)
//  3. Subtle top-left prismatic cyan dispersion whisper (n ~ 1.5 glass refraction)
//  4. Razor-sharp top-left primary specular bevel crescent
//  5. Bright bottom-right internal caustic bounce rim
//  6. Curved radial dome specular catchlight (instead of a flat stripe)
static UIImage *KyoTokGlassRimOverlayForImage(UIImage *mask, UIColor *activeTint) {
    if (!mask || mask.size.width < 4.0 || mask.size.height < 4.0) return nil;
    CGFloat tr = 0, tg = 0, tb = 0, ta = 0;
    BOOL isActive = (activeTint != nil);
    if (isActive) {
        [activeTint getRed:&tr green:&tg blue:&tb alpha:&ta];
    }
    NSString *key = [NSString stringWithFormat:@"v2_%p_%.0fx%.0f_%.1f_%d_%.2f_%.2f_%.2f",
                     mask.CGImage, mask.size.width, mask.size.height, mask.scale,
                     isActive, tr, tg, tb];
    NSCache<NSString *, UIImage *> *cache = KyoTokGlassRimCache();
    UIImage *cached = [cache objectForKey:key];
    if (cached) return cached;

    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
    fmt.opaque = NO;
    fmt.scale = MAX(mask.scale, UIScreen.mainScreen.scale);
    CGRect rect = CGRectMake(0.0, 0.0, mask.size.width, mask.size.height);
    CGFloat minDim = MIN(rect.size.width, rect.size.height);
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:mask.size format:fmt];

    UIImage *overlay = [renderer imageWithActions:^(UIGraphicsImageRendererContext *rctx) {
        CGContextRef ctx = rctx.CGContext;
        CGFloat rimInset = MAX(0.85, minDim * 0.036);
        CGFloat meniscusOuter = MAX(1.0, minDim * 0.042);
        CGFloat meniscusInner = MAX(2.3, minDim * 0.095);

        // 1. Inner refractive dark meniscus right inside the crystal rim (convex glass lens thickness).
        CGContextBeginTransparencyLayer(ctx, NULL);
        [mask drawInRect:CGRectInset(rect, meniscusOuter, meniscusOuter)];
        [[UIColor colorWithRed:0.02 green:0.04 blue:0.08 alpha:(isActive ? 0.22 : 0.16)] setFill];
        UIRectFillUsingBlendMode(rect, kCGBlendModeSourceIn);
        [mask drawInRect:CGRectInset(rect, meniscusInner, meniscusInner)
               blendMode:kCGBlendModeDestinationOut
                   alpha:1.0];
        CGContextEndTransparencyLayer(ctx);

        // 2. Continuous Fresnel perimeter crystal outline.
        CGContextBeginTransparencyLayer(ctx, NULL);
        [mask drawInRect:rect];
        [[UIColor colorWithWhite:1.0 alpha:(isActive ? 0.58 : 0.72)] setFill];
        UIRectFillUsingBlendMode(rect, kCGBlendModeSourceIn);
        [mask drawInRect:CGRectInset(rect, rimInset, rimInset)
               blendMode:kCGBlendModeDestinationOut
                   alpha:1.0];
        CGContextEndTransparencyLayer(ctx);

        // 3. Subtle optical prismatic dispersion whisper along upper-left edge (ice-cyan refraction).
        if (!isActive) {
            CGContextBeginTransparencyLayer(ctx, NULL);
            [mask drawInRect:CGRectInset(rect, 0.4, 0.4)];
            [[UIColor colorWithRed:0.78 green:0.94 blue:1.0 alpha:0.32] setFill];
            UIRectFillUsingBlendMode(rect, kCGBlendModeSourceIn);
            [mask drawInRect:CGRectOffset(rect, 2.2, 2.3)
                   blendMode:kCGBlendModeDestinationOut
                       alpha:1.0];
            CGContextEndTransparencyLayer(ctx);
        }

        // 4. Razor-sharp top-left specular bevel catchlight.
        CGContextBeginTransparencyLayer(ctx, NULL);
        [mask drawInRect:rect];
        [[UIColor colorWithWhite:1.0 alpha:(isActive ? 0.96 : 0.98)] setFill];
        UIRectFillUsingBlendMode(rect, kCGBlendModeSourceIn);
        [mask drawInRect:CGRectOffset(rect, 1.45, 1.60)
               blendMode:kCGBlendModeDestinationOut
                   alpha:1.0];
        CGContextEndTransparencyLayer(ctx);

        // 5. Bottom-right internal caustic bounce rim (light refracting out the lower face).
        CGContextBeginTransparencyLayer(ctx, NULL);
        [mask drawInRect:rect];
        UIColor *causticColor = isActive
            ? [UIColor colorWithRed:MIN(1.0, tr * 0.45 + 0.55)
                              green:MIN(1.0, tg * 0.45 + 0.55)
                               blue:MIN(1.0, tb * 0.45 + 0.55)
                              alpha:0.94]
            : [UIColor colorWithRed:1.0 green:0.97 blue:0.99 alpha:0.82];
        [causticColor setFill];
        UIRectFillUsingBlendMode(rect, kCGBlendModeSourceIn);
        [mask drawInRect:CGRectOffset(rect, -1.15, -1.20)
               blendMode:kCGBlendModeDestinationOut
                   alpha:1.0];
        CGContextEndTransparencyLayer(ctx);

        // 6. Curved radial dome specular catchlight (conforms naturally to curved glass lobes).
        CGContextBeginTransparencyLayer(ctx, NULL);
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        NSArray *gradColors = @[
            (id)[UIColor colorWithWhite:1.0 alpha:(isActive ? 0.48 : 0.52)].CGColor,
            (id)[UIColor colorWithWhite:1.0 alpha:(isActive ? 0.14 : 0.18)].CGColor,
            (id)[UIColor colorWithWhite:1.0 alpha:0.0].CGColor,
        ];
        CGFloat locs[3] = { 0.0, 0.48, 1.0 };
        CGGradientRef grad = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)gradColors, locs);
        CGPoint center = CGPointMake(rect.size.width * 0.34, rect.size.height * 0.16);
        CGContextDrawRadialGradient(ctx, grad, center, 0.0, center, minDim * 0.58, 0);
        CGGradientRelease(grad);
        CGColorSpaceRelease(cs);
        [mask drawInRect:CGRectInset(rect, 1.15, 1.15)
               blendMode:kCGBlendModeDestinationIn
                   alpha:1.0];
        CGContextEndTransparencyLayer(ctx);
    }];

    if (overlay) {
        [cache setObject:overlay forKey:key];
    }
    return overlay;
}

static void KyoTokApplyAvatarGlassHalo(UIView *target, CGFloat size) {
    if (!target || !target.superview || size < 24.0) return;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"];
    if (!enabled || UIAccessibilityIsReduceTransparencyEnabled()) {
        UIView *old = objc_getAssociatedObject(target, KyoTokRailGlassPillKey);
        if (old) {
            [old removeFromSuperview];
            objc_setAssociatedObject(target, KyoTokRailGlassPillKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return;
    }

    NSString *shapeID = [KyoTokSettings selectedAvatarShapeID];
    BOOL isCircle = (!shapeID.length || [shapeID isEqualToString:@"default"] || [shapeID isEqualToString:@"circle"]);

    UIView *host = target.superview;
    CGRect haloFrame = CGRectMake(CGRectGetMidX(target.frame) - size * 0.5,
                                  CGRectGetMidY(target.frame) - size * 0.5,
                                  size, size);

    UIColor *sharedGlassTint = KyoTokFeedRailBaseTintColor();
    UIView *halo = objc_getAssociatedObject(target, KyoTokRailGlassPillKey);
    if (isCircle) {
        if (!halo || ![halo isKindOfClass:[UIVisualEffectView class]]) {
            [halo removeFromSuperview];
            UIColor *circleTint = sharedGlassTint ?: [UIColor colorWithWhite:1.0 alpha:0.22];
            UIVisualEffect *eff = KyoTokSuiteMakeGlassEffect(YES, NO, circleTint);
            if (!eff) return;
            UIVisualEffectView *ev = [[UIVisualEffectView alloc] initWithEffect:eff];
            ev.userInteractionEnabled = NO;
            ev.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
            ev.layer.masksToBounds = YES;
            ev.layer.cornerCurve = kCACornerCurveContinuous;
            ev.layer.borderWidth = 1.15;
            ev.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.78].CGColor;
            objc_setAssociatedObject(ev, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(ev, KyoTokRailAppliedBaseTintKey, sharedGlassTint, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(target, KyoTokRailGlassPillKey, ev, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            halo = ev;
        } else {
            UIColor *prevTint = objc_getAssociatedObject(halo, KyoTokRailAppliedBaseTintKey);
            BOOL same = (prevTint == sharedGlassTint) || (prevTint && sharedGlassTint && [prevTint isEqual:sharedGlassTint]);
            if (!same) {
                UIColor *circleTint = sharedGlassTint ?: [UIColor colorWithWhite:1.0 alpha:0.22];
                ((UIVisualEffectView *)halo).effect = KyoTokSuiteMakeGlassEffect(YES, NO, circleTint);
                objc_setAssociatedObject(halo, KyoTokRailAppliedBaseTintKey, sharedGlassTint, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }
        halo.frame = haloFrame;
        halo.layer.cornerRadius = size * 0.5;
    } else {
        // Match custom avatar shape (wavy, squircle, hexagon...) with bright juicy glass + shared tint.
        if (!halo || [halo isKindOfClass:[UIVisualEffectView class]]) {
            [halo removeFromSuperview];
            UIView *wrap = [[UIView alloc] initWithFrame:haloFrame];
            wrap.userInteractionEnabled = NO;
            wrap.backgroundColor = [UIColor clearColor];
            objc_setAssociatedObject(wrap, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

            UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialLight]];
            blur.frame = wrap.bounds;
            blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
            blur.userInteractionEnabled = NO;
            blur.alpha = 1.0;
            objc_setAssociatedObject(blur, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

            CAGradientLayer *glaze = [CAGradientLayer layer];
            glaze.frame = blur.contentView.bounds;
            glaze.startPoint = CGPointMake(0.12, 0.0);
            glaze.endPoint = CGPointMake(0.88, 1.0);
            glaze.locations = @[ @0.0, @0.35, @0.68, @1.0 ];
            [blur.contentView.layer addSublayer:glaze];
            objc_setAssociatedObject(wrap, KyoTokRailGlassTintKey, glaze, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

            [wrap addSubview:blur];

            CAShapeLayer *rim = [CAShapeLayer layer];
            rim.fillColor = [UIColor clearColor].CGColor;
            rim.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.88].CGColor;
            rim.lineWidth = 1.3;
            [wrap.layer addSublayer:rim];
            objc_setAssociatedObject(wrap, KyoTokRailGlassRimKey, rim, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(target, KyoTokRailGlassPillKey, wrap, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            halo = wrap;
        }
        halo.frame = haloFrame;
        CAGradientLayer *glaze = objc_getAssociatedObject(halo, KyoTokRailGlassTintKey);
        if (glaze) {
            glaze.frame = halo.bounds;
            if (sharedGlassTint) {
                glaze.colors = @[
                    (id)[UIColor colorWithWhite:1.0 alpha:0.56].CGColor,
                    (id)[sharedGlassTint colorWithAlphaComponent:0.32].CGColor,
                    (id)[sharedGlassTint colorWithAlphaComponent:0.22].CGColor,
                    (id)[UIColor colorWithWhite:1.0 alpha:0.46].CGColor,
                ];
            } else {
                glaze.colors = @[
                    (id)[UIColor colorWithWhite:1.0 alpha:0.58].CGColor,
                    (id)[UIColor colorWithWhite:1.0 alpha:0.16].CGColor,
                    (id)[UIColor colorWithWhite:1.0 alpha:0.08].CGColor,
                    (id)[UIColor colorWithWhite:1.0 alpha:0.46].CGColor,
                ];
            }
        }
        CGPathRef path = KyoTokCopyAvatarShapePath(shapeID, halo.bounds);
        if (path) {
            CAShapeLayer *mask = [halo.layer.mask isKindOfClass:[CAShapeLayer class]]
                ? (CAShapeLayer *)halo.layer.mask
                : [CAShapeLayer layer];
            mask.frame = halo.bounds;
            mask.path = path;
            halo.layer.mask = mask;
            CAShapeLayer *rim = objc_getAssociatedObject(halo, KyoTokRailGlassRimKey);
            if (rim) {
                rim.frame = halo.bounds;
                rim.path = path;
            }
            CGPathRelease(path);
        }
    }

    if (halo.superview != host) {
        [host insertSubview:halo belowSubview:target];
    } else {
        NSUInteger bIdx = [host.subviews indexOfObject:halo];
        NSUInteger tIdx = [host.subviews indexOfObject:target];
        if (bIdx != NSNotFound && tIdx != NSNotFound && bIdx > tIdx) {
            [host insertSubview:halo belowSubview:target];
        }
    }
    halo.alpha = 1.0;
    halo.hidden = target.hidden || (target.alpha < 0.05);
}

void KyoTokStyleFeedAvatarView(UIView *avatarView) {
    if (![avatarView isKindOfClass:[UIView class]]) return;
    CGFloat w = CGRectGetWidth(avatarView.bounds);
    CGFloat h = CGRectGetHeight(avatarView.bounds);
    if (w < 30.0 || w > 72.0 || h < 30.0 || h > 72.0) return;
    // Tight +1.5 pt radius (+3 pt diameter) crystal halo matching the avatar's exact shape.
    KyoTokApplyAvatarGlassHalo(avatarView, MAX(w, h) + 3.0);
}

static void KyoTokApplyGlassSilhouetteToIcon(UIImageView *origIV,
                                             NSNumber *overrideActive,
                                             NSNumber *overrideIsFavorite,
                                             BOOL forceAnimate) {
    if (!origIV || !origIV.superview) return;
    if (!origIV.image && overrideActive == nil) return;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"];
    if (!enabled || UIAccessibilityIsReduceTransparencyEnabled()) {
        UIView *old = objc_getAssociatedObject(origIV, KyoTokRailGlassPillKey);
        if (old) {
            [old removeFromSuperview];
            objc_setAssociatedObject(origIV, KyoTokRailGlassPillKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        objc_setAssociatedObject(origIV, KyoTokRailGlassActiveKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(origIV, KyoTokRailForcedActiveKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(origIV, KyoTokRailForcedUntilKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (origIV.alpha < 0.99) origIV.alpha = 1.0;
        return;
    }

    UIImage *effectiveImage = origIV.image;
    if (!effectiveImage) return;

    UIColor *detectedTint = KyoTokDetectIconActiveTint(origIV);
    BOOL detectedActive = (detectedTint != nil);

    CFTimeInterval now = CACurrentMediaTime();
    NSNumber *forcedActiveNum = objc_getAssociatedObject(origIV, KyoTokRailForcedActiveKey);
    NSNumber *forcedUntilNum = objc_getAssociatedObject(origIV, KyoTokRailForcedUntilKey);
    NSNumber *forcedFavNum = objc_getAssociatedObject(origIV, KyoTokRailForcedFavKey);

    BOOL isActive = detectedActive;
    UIColor *activeTint = detectedTint;
    BOOL usingForce = NO;

    if (overrideActive != nil) {
        isActive = overrideActive.boolValue;
        usingForce = YES;
        BOOL isFav = overrideIsFavorite ? overrideIsFavorite.boolValue : NO;
        activeTint = isActive ? (isFav ? KyoTokGoldFavoriteTint() : KyoTokRubyLikeTint()) : nil;
    } else if (forcedActiveNum && forcedUntilNum && now < forcedUntilNum.doubleValue) {
        if (detectedActive == forcedActiveNum.boolValue) {
            // TikTok's real image has caught up to our instant state! Clear lock.
            objc_setAssociatedObject(origIV, KyoTokRailForcedActiveKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(origIV, KyoTokRailForcedUntilKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        } else {
            // Hold our instant state while TikTok finishes swapping its image so it never flickers back.
            isActive = forcedActiveNum.boolValue;
            usingForce = YES;
            BOOL isFav = forcedFavNum ? forcedFavNum.boolValue : NO;
            activeTint = isActive ? (isFav ? KyoTokGoldFavoriteTint() : KyoTokRubyLikeTint()) : nil;
        }
    } else if (forcedActiveNum) {
        objc_setAssociatedObject(origIV, KyoTokRailForcedActiveKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(origIV, KyoTokRailForcedUntilKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    UIView *host = origIV.superview;
    UIView *wrap = objc_getAssociatedObject(origIV, KyoTokRailGlassPillKey);
    if (!wrap) {
        wrap = [[UIView alloc] initWithFrame:origIV.frame];
        wrap.userInteractionEnabled = NO;
        wrap.backgroundColor = [UIColor clearColor];
        wrap.layer.shadowColor = [UIColor blackColor].CGColor;
        wrap.layer.shadowOpacity = 0.28f;
        wrap.layer.shadowRadius = 4.0f;
        wrap.layer.shadowOffset = CGSizeMake(0.0, 1.5);
        objc_setAssociatedObject(wrap, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        UIView *masked = [[UIView alloc] initWithFrame:wrap.bounds];
        masked.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        masked.userInteractionEnabled = NO;
        objc_setAssociatedObject(masked, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        // Layer 1: Live backdrop refraction (video colors glow softly through the sculpted glass).
        UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialLight]];
        blur.frame = masked.bounds;
        blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        blur.userInteractionEnabled = NO;
        blur.alpha = 1.0;
        objc_setAssociatedObject(blur, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        // Layer 2: Crystal-clear lift (inactive) or rich ruby/gold stained glass body (active).
        UIView *tintView = [[UIView alloc] initWithFrame:blur.contentView.bounds];
        tintView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        tintView.userInteractionEnabled = NO;
        tintView.backgroundColor = [UIColor clearColor];
        objc_setAssociatedObject(tintView, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [blur.contentView addSubview:tintView];
        objc_setAssociatedObject(wrap, KyoTokRailGlassTintKey, tintView, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        // Layer 3: 4-stop internal glass depth + bottom caustic volume gradient.
        CAGradientLayer *sheen = [CAGradientLayer layer];
        sheen.frame = blur.contentView.bounds;
        sheen.startPoint = CGPointMake(0.14, 0.0);
        sheen.endPoint = CGPointMake(0.86, 1.0);
        sheen.locations = @[ @0.0, @0.32, @0.68, @1.0 ];
        [blur.contentView.layer addSublayer:sheen];
        objc_setAssociatedObject(wrap, KyoTokRailGlassRimKey, sheen, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        [masked addSubview:blur];

        // Layer 4: Cached CoreGraphics 6-layer sculpted Fresnel + specular bevel + dispersion + caustics.
        UIImageView *rimIV = [[UIImageView alloc] initWithFrame:masked.bounds];
        rimIV.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        rimIV.userInteractionEnabled = NO;
        rimIV.contentMode = origIV.contentMode;
        objc_setAssociatedObject(rimIV, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [masked addSubview:rimIV];
        objc_setAssociatedObject(wrap, KyoTokRailGlassRimImageViewKey, rimIV, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        [wrap addSubview:masked];

        UIImageView *maskIV = [[UIImageView alloc] initWithFrame:masked.bounds];
        maskIV.contentMode = origIV.contentMode;
        maskIV.image = effectiveImage;
        masked.maskView = maskIV;

        objc_setAssociatedObject(origIV, KyoTokRailGlassPillKey, wrap, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    if (wrap.superview != host) {
        [host insertSubview:wrap aboveSubview:origIV];
    }
    // Preserve active transform/animations while updating geometry so springs never stutter.
    if (CGAffineTransformIsIdentity(wrap.transform) && wrap.layer.animationKeys.count == 0) {
        wrap.frame = origIV.frame;
    } else {
        wrap.bounds = CGRectMake(0.0, 0.0, CGRectGetWidth(origIV.bounds), CGRectGetHeight(origIV.bounds));
        wrap.center = origIV.center;
    }
    wrap.hidden = host.hidden;
    wrap.alpha = 1.0;

    UIView *masked = wrap.subviews.firstObject;
    if (masked) {
        masked.frame = wrap.bounds;
        UIImageView *maskIV = [masked.maskView isKindOfClass:[UIImageView class]]
            ? (UIImageView *)masked.maskView
            : [[UIImageView alloc] initWithFrame:masked.bounds];
        maskIV.frame = masked.bounds;
        maskIV.contentMode = origIV.contentMode;
        if (maskIV.image != effectiveImage) {
            maskIV.image = effectiveImage;
        }
        masked.maskView = maskIV;
    }

    NSNumber *prevActive = objc_getAssociatedObject(origIV, KyoTokRailGlassActiveKey);
    BOOL stateFlipped = (prevActive != nil && prevActive.boolValue != isActive);
    BOOL shouldAnimateFlip = (forceAnimate && stateFlipped) ||
                             (stateFlipped && !usingForce && (now - KyoTokLastRailInteractionTime) < 0.85);

    UIImage *newRimImage = KyoTokGlassRimOverlayForImage(effectiveImage, activeTint);
    UIImageView *rimIV = objc_getAssociatedObject(wrap, KyoTokRailGlassRimImageViewKey);
    UIView *tintView = objc_getAssociatedObject(wrap, KyoTokRailGlassTintKey);
    CAGradientLayer *sheen = objc_getAssociatedObject(wrap, KyoTokRailGlassRimKey);

    UIColor *sharedGlassTint = KyoTokFeedRailBaseTintColor();
    UIColor *targetTintBg = isActive
        ? [activeTint colorWithAlphaComponent:0.80]
        : (sharedGlassTint ?: [UIColor colorWithWhite:1.0 alpha:0.19]);
    NSArray *targetSheenColors = isActive
        ? @[
            (id)[UIColor colorWithWhite:1.0 alpha:0.50].CGColor,
            (id)[activeTint colorWithAlphaComponent:0.26].CGColor,
            (id)[activeTint colorWithAlphaComponent:0.48].CGColor,
            (id)[activeTint colorWithAlphaComponent:0.78].CGColor,
          ]
        : (sharedGlassTint
            ? @[
                (id)[UIColor colorWithWhite:1.0 alpha:0.54].CGColor,
                (id)[sharedGlassTint colorWithAlphaComponent:0.22].CGColor,
                (id)[sharedGlassTint colorWithAlphaComponent:0.14].CGColor,
                (id)[UIColor colorWithWhite:1.0 alpha:0.44].CGColor,
              ]
            : @[
                (id)[UIColor colorWithWhite:1.0 alpha:0.54].CGColor,
                (id)[UIColor colorWithWhite:1.0 alpha:0.14].CGColor,
                (id)[UIColor colorWithWhite:1.0 alpha:0.06].CGColor,
                (id)[UIColor colorWithWhite:1.0 alpha:0.44].CGColor,
              ]);

    wrap.layer.shadowColor = [UIColor blackColor].CGColor;
    wrap.layer.shadowOpacity = 0.28f;
    wrap.layer.shadowRadius = 4.0f;
    wrap.layer.shadowOffset = CGSizeMake(0.0, 1.5);

    if (shouldAnimateFlip) {
        UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc]
            initWithStyle:(isActive ? UIImpactFeedbackStyleMedium : UIImpactFeedbackStyleLight)];
        [haptic impactOccurredWithIntensity:(isActive ? 0.60 : 0.35)];

        UIViewPropertyAnimator *existing = objc_getAssociatedObject(wrap, KyoTokRailPressAnimatorKey);
        if (existing) {
            [existing stopAnimation:YES];
            objc_setAssociatedObject(wrap, KyoTokRailPressAnimatorKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        [wrap.layer removeAllAnimations];

        if (rimIV) {
            rimIV.frame = wrap.bounds;
            rimIV.contentMode = origIV.contentMode;
            rimIV.image = newRimImage;
        }
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        if (sheen) {
            sheen.frame = wrap.bounds;
            sheen.colors = targetSheenColors;
        }
        [CATransaction commit];

        if (!UIAccessibilityIsReduceMotionEnabled()) {
            // Zero-latency atomic frame: color + spring start and settle on the exact same frame.
            wrap.transform = CGAffineTransformMakeScale(isActive ? 0.84 : 0.88, isActive ? 0.84 : 0.88);
            [UIView animateWithDuration:(isActive ? 0.30 : 0.22)
                                  delay:0.0
                 usingSpringWithDamping:(isActive ? 0.56 : 0.78)
                  initialSpringVelocity:(isActive ? 0.90 : 0.45)
                                options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                             animations:^{
                if (tintView) tintView.backgroundColor = targetTintBg;
                wrap.transform = CGAffineTransformIdentity;
            } completion:nil];
        } else {
            if (tintView) tintView.backgroundColor = targetTintBg;
        }
    } else {
        UIColor *prevBase = objc_getAssociatedObject(wrap, KyoTokRailAppliedBaseTintKey);
        BOOL sameBase = (prevBase == sharedGlassTint) || (prevBase && sharedGlassTint && [prevBase isEqual:sharedGlassTint]);
        BOOL alreadyMatches = (prevActive != nil && prevActive.boolValue == isActive && rimIV.image == newRimImage && sameBase);
        if (!alreadyMatches) {
            if (rimIV) {
                rimIV.frame = wrap.bounds;
                rimIV.contentMode = origIV.contentMode;
                rimIV.image = newRimImage;
            }
            [CATransaction begin];
            [CATransaction setDisableActions:YES];
            if (tintView) tintView.backgroundColor = targetTintBg;
            if (sheen) {
                sheen.frame = wrap.bounds;
                sheen.colors = targetSheenColors;
            }
            [CATransaction commit];
        } else if (sheen && !CGRectEqualToRect(sheen.frame, wrap.bounds)) {
            [CATransaction begin];
            [CATransaction setDisableActions:YES];
            sheen.frame = wrap.bounds;
            [CATransaction commit];
        }
    }
    objc_setAssociatedObject(wrap, KyoTokRailAppliedBaseTintKey, sharedGlassTint, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(origIV, KyoTokRailGlassActiveKey, @(isActive), OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    if (origIV.alpha > 0.01) {
        origIV.alpha = 0.0;
    }
}

void KyoTokTriggerFeedButtonState(UIView *button, BOOL active, BOOL isFavorite, BOOL animated) {
    if (![button isKindOfClass:[UIView class]]) return;
    if (![KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) return;
    KyoTokLastRailInteractionTime = CACurrentMediaTime();

    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:button];
    NSUInteger head = 0;
    while (head < queue.count && head < 48) {
        UIView *cur = queue[head++];
        if (objc_getAssociatedObject(cur, KyoTokSuiteIsGlassTagKey)) continue;
        if (KyoTokIsOverlayAnimationView(cur)) {
            if (cur.alpha > 0.01) cur.alpha = 0.0;
            continue;
        }
        if ([cur isKindOfClass:[UIImageView class]]) {
            UIImageView *iv = (UIImageView *)cur;
            CGFloat w = CGRectGetWidth(iv.bounds);
            CGFloat h = CGRectGetHeight(iv.bounds);
            BOOL alreadyStyled = (objc_getAssociatedObject(iv, KyoTokRailGlassPillKey) != nil);
            if ((alreadyStyled || !iv.hidden) && iv.image && w >= 24.0 && w <= 48.0 && h >= 24.0 && h <= 48.0) {
                objc_setAssociatedObject(iv, KyoTokRailForcedActiveKey, @(active), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                objc_setAssociatedObject(iv, KyoTokRailForcedUntilKey, @(CACurrentMediaTime() + 0.75), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                objc_setAssociatedObject(iv, KyoTokRailForcedFavKey, @(isFavorite), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                KyoTokApplyGlassSilhouetteToIcon(iv, @(active), @(isFavorite), animated);
                return;
            }
        }
        [queue addObjectsFromArray:cur.subviews];
    }
}

void KyoTokAnimateFeedButtonPress(UIView *button, BOOL pressed) {
    if (![button isKindOfClass:[UIView class]]) return;
    if (![KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) return;
    if (UIAccessibilityIsReduceMotionEnabled()) return;

    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:button];
    NSUInteger head = 0;
    while (head < queue.count && head < 36) {
        UIView *cur = queue[head++];
        if ([cur isKindOfClass:[UIImageView class]]) {
            UIView *wrap = objc_getAssociatedObject(cur, KyoTokRailGlassPillKey);
            if (wrap) {
                // On finger-up, do not cancel an atomic state-flip spring that is already running.
                if (!pressed && wrap.layer.animationKeys.count > 0) return;
                UIViewPropertyAnimator *prev = objc_getAssociatedObject(wrap, KyoTokRailPressAnimatorKey);
                if (prev) [prev stopAnimation:YES];
                UIViewPropertyAnimator *anim = [[UIViewPropertyAnimator alloc]
                    initWithDuration:0.0
                    timingParameters:KyoTokRailSpring(pressed ? 0.92 : 0.84, pressed ? 0.14 : 0.22)];
                [anim addAnimations:^{
                    wrap.transform = pressed
                        ? CGAffineTransformMakeScale(0.90, 0.90)
                        : CGAffineTransformIdentity;
                }];
                objc_setAssociatedObject(wrap, KyoTokRailPressAnimatorKey, anim, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                [anim startAnimation];
                return;
            }
        }
        [queue addObjectsFromArray:cur.subviews];
    }
}

void KyoTokStyleFeedVideoButtonView(UIView *button) {
    if (![button isKindOfClass:[UIView class]]) return;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"];
    NSArray<NSString *> *skipIconTokens = @[ @"Avatar", @"Ring", @"Follow", @"Music", @"Audio", @"Cover", @"Disc", @"Album", @"Live" ];
    if (KyoTokViewOrAncestorMatches(button, skipIconTokens, 3)) return;

    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:button];
    NSUInteger head = 0;
    while (head < queue.count && head < 48) {
        UIView *cur = queue[head++];
        if (objc_getAssociatedObject(cur, KyoTokSuiteIsGlassTagKey)) continue;
        if (KyoTokIsOverlayAnimationView(cur)) {
            if (enabled) {
                if (cur.alpha > 0.01) cur.alpha = 0.0;
            } else {
                if (cur.alpha < 0.05) cur.alpha = 1.0;
            }
            continue;
        }
        if ([cur isKindOfClass:[UIImageView class]]) {
            UIImageView *iv = (UIImageView *)cur;
            CGFloat w = CGRectGetWidth(iv.bounds);
            CGFloat h = CGRectGetHeight(iv.bounds);
            BOOL alreadyStyled = (objc_getAssociatedObject(iv, KyoTokRailGlassPillKey) != nil);
            if ((alreadyStyled || !iv.hidden) && iv.image && w >= 24.0 && w <= 48.0 && h >= 24.0 && h <= 48.0) {
                KyoTokApplyGlassSilhouetteToIcon(iv, nil, nil, NO);
                continue;
            }
        }
        [queue addObjectsFromArray:cur.subviews];
    }
}

void KyoTokStyleFeedRightRailView(UIView *container) {
    if (![container isKindOfClass:[UIView class]]) return;
    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"];
    NSArray<NSString *> *skipIconTokens = @[ @"Avatar", @"Ring", @"Follow", @"Music", @"Audio", @"Cover", @"Disc", @"Album", @"Live" ];
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:container];
    NSUInteger head = 0;
    while (head < queue.count && head < 140) {
        UIView *cur = queue[head++];
        if (objc_getAssociatedObject(cur, KyoTokSuiteIsGlassTagKey)) continue;

        if (!enabled) {
            KyoTokRestoreViewStyleIfNeeded(cur);
            UIView *old = objc_getAssociatedObject(cur, KyoTokRailGlassPillKey);
            if (old) {
                [old removeFromSuperview];
                objc_setAssociatedObject(cur, KyoTokRailGlassPillKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            objc_setAssociatedObject(cur, KyoTokRailGlassActiveKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(cur, KyoTokRailForcedActiveKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(cur, KyoTokRailForcedUntilKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (([cur isKindOfClass:[UIImageView class]] || KyoTokIsOverlayAnimationView(cur)) && cur.alpha < 0.05) {
                cur.alpha = 1.0;
            }
        } else {
            KyoTokRestoreViewStyleIfNeeded(cur);
            if (KyoTokIsOverlayAnimationView(cur)) {
                if (!KyoTokViewOrAncestorMatches(cur, skipIconTokens, 4) && cur.alpha > 0.01) {
                    cur.alpha = 0.0;
                }
                continue;
            }
            CGFloat w = CGRectGetWidth(cur.bounds);
            CGFloat h = CGRectGetHeight(cur.bounds);
            NSString *cn = NSStringFromClass([cur class]);
            BOOL isAvatar = [cn containsString:@"Avatar"] && ![cn containsString:@"Ring"] &&
                            w >= 38.0 && w <= 68.0 && h >= 38.0 && h <= 68.0;
            if (isAvatar) {
                KyoTokApplyAvatarGlassHalo(cur, MAX(w, h) + 3.0);
                continue;
            }
            if ([cur isKindOfClass:[UIImageView class]]) {
                UIImageView *iv = (UIImageView *)cur;
                BOOL alreadyStyled = (objc_getAssociatedObject(iv, KyoTokRailGlassPillKey) != nil);
                if ((alreadyStyled || !iv.hidden) && iv.image &&
                    w >= 24.0 && w <= 48.0 && h >= 24.0 && h <= 48.0 &&
                    !KyoTokViewOrAncestorMatches(iv, skipIconTokens, 4)) {
                    KyoTokApplyGlassSilhouetteToIcon(iv, nil, nil, NO);
                    continue;
                }
            }
        }
        [queue addObjectsFromArray:cur.subviews];
    }
}
