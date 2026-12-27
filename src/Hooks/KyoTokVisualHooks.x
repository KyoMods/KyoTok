%config(generator=internal);
#import "KyoTokHooksPrivate.h"

static const void *KyoTokAvatarMaskLayerKey = &KyoTokAvatarMaskLayerKey;
static const void *KyoTokAvatarLastShapeKey = &KyoTokAvatarLastShapeKey;
static const void *KyoTokAvatarWasCustomKey = &KyoTokAvatarWasCustomKey;
static const void *KyoTokBorderHiddenByShapeKey = &KyoTokBorderHiddenByShapeKey;
static const void *KyoTokAvatarOrigBorderWidthKey = &KyoTokAvatarOrigBorderWidthKey;
static const void *KyoTokRingIsOursKey = &KyoTokRingIsOursKey;
static const void *KyoTokRingOrigPathKey = &KyoTokRingOrigPathKey;
static const void *KyoTokRingOrigLineWidthKey = &KyoTokRingOrigLineWidthKey;
static const void *KyoTokRingOrigLineJoinKey = &KyoTokRingOrigLineJoinKey;
static const void *KyoTokRingOrigMaskKey = &KyoTokRingOrigMaskKey;
static const void *KyoTokRingOverlayLayerKey = &KyoTokRingOverlayLayerKey;
static const void *KyoTokRingFallbackGradKey = &KyoTokRingFallbackGradKey;
static const void *KyoTokRingLastKey = &KyoTokRingLastKey;
static const void *KyoTokRingAppliedPathKey = &KyoTokRingAppliedPathKey;
static const void *KyoTokRingHiddenByUsKey = &KyoTokRingHiddenByUsKey;
static const void *KyoTokAvatarWasShapedKey = &KyoTokAvatarWasShapedKey;

static NSHashTable<CALayer *> *KyoTokActiveStoryRingLayers(void) {
    static NSHashTable<CALayer *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

static NSHashTable<UIView *> *KyoTokActiveStoryRingViews(void) {
    static NSHashTable<UIView *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

static NSHashTable<UIView *> *KyoTokActiveAvatarViews(void) {
    static NSHashTable<UIView *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

static NSHashTable<TTKStoryAvatarView *> *KyoTokActiveStoryAvatarViews(void) {
    static NSHashTable<TTKStoryAvatarView *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

static NSHashTable<TTKCommentAvatarView *> *KyoTokActiveCommentAvatarViews(void) {
    static NSHashTable<TTKCommentAvatarView *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

static Class KyoTokTTKAvatarAvatarViewClass(void) {
    static Class cls = Nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cls = objc_getClass("TTKAvatarAvatarView");
    });
    return cls;
}

void KyoTokApplyRoundedCoverToCell(UICollectionViewCell *cell, BOOL rounded) {
    if (![cell isKindOfClass:[UICollectionViewCell class]]) return;
    CGFloat radius = rounded ? 11.0 : 0.0;
    // Always keep clipping enabled so AspectFill covers never overflow adjacent grid tiles.
    cell.clipsToBounds = YES;
    cell.contentView.clipsToBounds = YES;
    cell.contentView.layer.cornerCurve = kCACornerCurveContinuous;
    cell.contentView.layer.cornerRadius = radius;
    cell.layer.cornerCurve = kCACornerCurveContinuous;
    cell.layer.cornerRadius = radius;

    UIImageView *img = nil;
    if ([cell respondsToSelector:@selector(imageView)]) {
        img = [(AWEUserWorkCollectionViewCell *)cell imageView];
    } else if ([cell respondsToSelector:@selector(coverImageView)]) {
        img = [(AWEDetailAwemeCollectionViewCell *)cell coverImageView];
    }
    if ([img isKindOfClass:[UIImageView class]]) {
        img.layer.cornerCurve = kCACornerCurveContinuous;
        img.layer.cornerRadius = radius;
        img.clipsToBounds = YES;
    }
}

static BOOL KyoTokIsSquareAvatarBounds(CGRect bounds) {
    CGFloat w = CGRectGetWidth(bounds);
    CGFloat h = CGRectGetHeight(bounds);
    return (w >= 20.0 && h >= 20.0 && fabs(w - h) <= 8.0);
}

static BOOL KyoTokShapeNeedsMaskLayer(NSString *shapeID) {
    return [shapeID isEqualToString:@"hexagon"] ||
           [shapeID isEqualToString:@"diamond"] ||
           [shapeID isEqualToString:@"heart"] ||
           [shapeID isEqualToString:@"wavy"];
}

static BOOL KyoTokIsAvatarExcludedClass(NSString *clsName) {
    if (!clsName.length) return NO;
    return [clsName containsString:@"Badge"] ||
           [clsName containsString:@"Plus"] ||
           [clsName containsString:@"RedDot"] ||
           [clsName containsString:@"Bubble"] ||
           [clsName containsString:@"Note"] ||
           [clsName containsString:@"Pendant"] ||
           [clsName containsString:@"Decoration"] ||
           [clsName containsString:@"Sticker"] ||
           [clsName containsString:@"LiveTag"] ||
           [clsName containsString:@"Indicator"];
}

static BOOL KyoTokViewHasOverlayBadgeChild(UIView *view) {
    if (!view || view.subviews.count == 0) return NO;
    CGRect expanded = CGRectInset(view.bounds, -2.0, -2.0);
    for (UIView *sub in view.subviews) {
        if (sub.hidden || sub.alpha <= 0.01) continue;
        NSString *subCls = NSStringFromClass([sub class]);
        if (KyoTokIsAvatarExcludedClass(subCls) || [subCls containsString:@"Follow"]) {
            return YES;
        }
        if (!CGRectIsEmpty(sub.frame) && !CGRectContainsRect(expanded, sub.frame)) {
            return YES;
        }
    }
    return NO;
}

static BOOL KyoTokIsLikelyAvatarBDImageView(UIView *view) {
    if (!view) return NO;
    Class avatarCls = KyoTokTTKAvatarAvatarViewClass();
    if (avatarCls && [view isKindOfClass:avatarCls]) return YES;
    NSString *clsName = NSStringFromClass([view class]);
    if (KyoTokIsAvatarExcludedClass(clsName)) return NO;
    if ([clsName containsString:@"Avatar"]) return YES;
    UIView *parent = view.superview;
    for (int i = 0; i < 4 && parent; i++) {
        NSString *pName = NSStringFromClass([parent class]);
        if ([pName containsString:@"ProfileAvatar"] ||
            [pName containsString:@"TTKAvatar"] ||
            [pName containsString:@"StoryAvatar"] ||
            [pName containsString:@"AWEIMAvatar"] ||
            [pName containsString:@"CommentAvatar"]) {
            return CGRectGetWidth(view.bounds) >= 28.0;
        }
        parent = parent.superview;
    }
    return NO;
}

static void KyoTokApplyAvatarShapeToView(UIView *view, NSString *shapeID) {
    if (![view isKindOfClass:[UIView class]]) return;
    CGRect bounds = view.bounds;
    if (!KyoTokIsSquareAvatarBounds(bounds)) return;

    NSString *effective = shapeID.length ? shapeID : @"circle";
    BOOL isCircle = [effective isEqualToString:@"circle"];
    BOOL wasCustom = [objc_getAssociatedObject(view, KyoTokAvatarWasCustomKey) boolValue];
    if (isCircle && !wasCustom) {
        return;
    }

    BOOL needsMask = KyoTokShapeNeedsMaskLayer(effective);
    CGFloat minDim = MIN(CGRectGetWidth(bounds), CGRectGetHeight(bounds));
    NSString *cacheKey = [NSString stringWithFormat:@"%@|%.1f|%.1f", effective,
                          CGRectGetWidth(bounds), CGRectGetHeight(bounds)];
    NSString *lastKey = objc_getAssociatedObject(view, KyoTokAvatarLastShapeKey);
    if ([lastKey isEqualToString:cacheKey]) {
        // Verify TikTok did not reset layer.mask or layer.cornerRadius on a later layout pass.
        if (isCircle) {
            if (!view.layer.mask && view.layer.masksToBounds &&
                fabs(view.layer.cornerRadius - minDim * 0.5) < 0.75) {
                return;
            }
        } else if (!needsMask) {
            CGFloat factor = [effective isEqualToString:@"squircle"] ? 0.30 : 0.18;
            if (!view.layer.mask && view.layer.masksToBounds &&
                [view.layer.cornerCurve isEqualToString:kCACornerCurveContinuous] &&
                fabs(view.layer.cornerRadius - minDim * factor) < 0.75) {
                return;
            }
        } else {
            CAShapeLayer *existingMask = objc_getAssociatedObject(view, KyoTokAvatarMaskLayerKey);
            if (existingMask && view.layer.mask == existingMask &&
                view.layer.masksToBounds && view.layer.borderWidth <= 0.01) {
                return;
            }
        }
    }

    NSNumber *origBorder = objc_getAssociatedObject(view, KyoTokAvatarOrigBorderWidthKey);

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (isCircle) {
        view.layer.mask = nil;
        view.layer.cornerCurve = kCACornerCurveCircular;
        view.layer.cornerRadius = minDim * 0.5;
        view.layer.masksToBounds = YES;
        if (origBorder) {
            view.layer.borderWidth = origBorder.doubleValue;
            objc_setAssociatedObject(view, KyoTokAvatarOrigBorderWidthKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        objc_setAssociatedObject(view, KyoTokAvatarLastShapeKey, cacheKey, OBJC_ASSOCIATION_COPY_NONATOMIC);
    } else if (!needsMask) {
        CGFloat factor = [effective isEqualToString:@"squircle"] ? 0.30 : 0.18;
        view.layer.mask = nil;
        view.layer.cornerCurve = kCACornerCurveContinuous;
        view.layer.cornerRadius = minDim * factor;
        view.layer.masksToBounds = YES;
        if (origBorder) {
            view.layer.borderWidth = origBorder.doubleValue;
            objc_setAssociatedObject(view, KyoTokAvatarOrigBorderWidthKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        objc_setAssociatedObject(view.layer, KyoTokAvatarWasShapedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(view, KyoTokAvatarWasCustomKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(view, KyoTokAvatarLastShapeKey, cacheKey, OBJC_ASSOCIATION_COPY_NONATOMIC);
    } else {
        CAShapeLayer *mask = objc_getAssociatedObject(view, KyoTokAvatarMaskLayerKey);
        if (!mask) {
            mask = [CAShapeLayer layer];
            objc_setAssociatedObject(view, KyoTokAvatarMaskLayerKey, mask, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (view.layer.borderWidth > 0.01) {
            if (!origBorder) {
                objc_setAssociatedObject(view, KyoTokAvatarOrigBorderWidthKey,
                                         @(view.layer.borderWidth), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            view.layer.borderWidth = 0.0;
        }
        CGPathRef path = KyoTokCopyAvatarShapePath(effective, bounds);
        mask.frame = bounds;
        mask.path = path;
        if (path) CGPathRelease(path);
        objc_setAssociatedObject(mask, KyoTokRingIsOursKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        view.layer.cornerRadius = 0.0;
        view.layer.mask = mask;
        view.layer.masksToBounds = YES;
        objc_setAssociatedObject(view.layer, KyoTokAvatarWasShapedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(view, KyoTokAvatarWasCustomKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(view, KyoTokAvatarLastShapeKey, cacheKey, OBJC_ASSOCIATION_COPY_NONATOMIC);
    }
    [CATransaction commit];
}

static BOOL KyoTokIsRingClassName(NSString *clsName) {
    if (!clsName.length) return NO;
    return [clsName containsString:@"Ring"] ||
           [clsName containsString:@"StrokeView"] ||
           [clsName containsString:@"StoryBorder"] ||
           [clsName containsString:@"AvatarBorder"] ||
           [clsName containsString:@"BorderView"] ||
           [clsName containsString:@"Halo"];
}

static CGFloat KyoTokAdaptiveRingLineWidth(CGFloat minDim, CGFloat nativeLineWidth) {
    CGFloat ideal = MAX(1.5, MIN(3.4, minDim * 0.031));
    if (nativeLineWidth >= 0.8 && nativeLineWidth <= 6.0) {
        return MAX(1.4, MIN(3.6, nativeLineWidth));
    }
    return ideal;
}

static BOOL KyoTokColorIsOpaqueEnough(CGColorRef color) {
    if (!color) return NO;
    return CGColorGetAlpha(color) > 0.05;
}

static BOOL KyoTokShapeLayerIsStrokedRing(CAShapeLayer *shape) {
    if (![shape isKindOfClass:[CAShapeLayer class]]) return NO;
    if ([objc_getAssociatedObject(shape, KyoTokRingIsOursKey) boolValue]) return NO;
    BOOL hasStroke = KyoTokColorIsOpaqueEnough(shape.strokeColor) && shape.lineWidth > 0.4;
    BOOL hollowFill = !KyoTokColorIsOpaqueEnough(shape.fillColor);
    return hasStroke && hollowFill;
}

static void KyoTokApplyPathToStrokedShapeLayer(CAShapeLayer *shape, NSString *effective, CGRect bounds, CGFloat lineWidth) {
    if (!shape || CGRectIsEmpty(bounds)) return;
    if (!objc_getAssociatedObject(shape, KyoTokRingOrigPathKey) && shape.path) {
        objc_setAssociatedObject(shape, KyoTokRingOrigPathKey,
                                 [UIBezierPath bezierPathWithCGPath:shape.path],
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (!objc_getAssociatedObject(shape, KyoTokRingOrigLineWidthKey)) {
        objc_setAssociatedObject(shape, KyoTokRingOrigLineWidthKey, @(shape.lineWidth),
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (!objc_getAssociatedObject(shape, KyoTokRingOrigLineJoinKey) && shape.lineJoin) {
        objc_setAssociatedObject(shape, KyoTokRingOrigLineJoinKey, shape.lineJoin,
                                 OBJC_ASSOCIATION_COPY_NONATOMIC);
    }

    CGRect strokeRect = CGRectInset(bounds, lineWidth * 0.5, lineWidth * 0.5);
    if (CGRectGetWidth(strokeRect) <= 4.0 || CGRectGetHeight(strokeRect) <= 4.0) return;
    CGPathRef path = KyoTokCopyAvatarShapePath(effective, strokeRect);
    shape.path = path;
    if (path) {
        objc_setAssociatedObject(shape, KyoTokRingAppliedPathKey,
                                 [UIBezierPath bezierPathWithCGPath:path],
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CGPathRelease(path);
    }
    shape.lineWidth = lineWidth;
    shape.lineJoin = kCALineJoinRound;
    shape.lineCap = kCALineCapRound;
    shape.fillColor = [UIColor clearColor].CGColor;
    objc_setAssociatedObject(shape, KyoTokAvatarWasCustomKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void KyoTokRestoreStrokedShapeLayer(CAShapeLayer *shape) {
    if (!shape || ![objc_getAssociatedObject(shape, KyoTokAvatarWasCustomKey) boolValue]) return;
    UIBezierPath *origPath = objc_getAssociatedObject(shape, KyoTokRingOrigPathKey);
    NSNumber *origLW = objc_getAssociatedObject(shape, KyoTokRingOrigLineWidthKey);
    NSString *origJoin = objc_getAssociatedObject(shape, KyoTokRingOrigLineJoinKey);
    if (origPath) shape.path = origPath.CGPath;
    if (origLW) shape.lineWidth = origLW.doubleValue;
    if (origJoin) shape.lineJoin = origJoin;
    objc_setAssociatedObject(shape, KyoTokAvatarWasCustomKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(shape, KyoTokRingAppliedPathKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(shape, KyoTokRingLastKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

static CAShapeLayer *KyoTokEnsureOurRingShapeMask(CALayer *targetLayer, NSString *effective, CGFloat lineWidth) {
    if (!targetLayer) return nil;
    CGRect b = targetLayer.bounds;
    if (!KyoTokIsSquareAvatarBounds(b)) return nil;

    if (!objc_getAssociatedObject(targetLayer, KyoTokRingOrigMaskKey) &&
        targetLayer.mask &&
        ![objc_getAssociatedObject(targetLayer.mask, KyoTokRingIsOursKey) boolValue]) {
        objc_setAssociatedObject(targetLayer, KyoTokRingOrigMaskKey, targetLayer.mask,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    CAShapeLayer *mask = objc_getAssociatedObject(targetLayer, KyoTokRingOverlayLayerKey);
    if (!mask) {
        mask = [CAShapeLayer layer];
        mask.fillColor = [UIColor clearColor].CGColor;
        mask.strokeColor = [UIColor whiteColor].CGColor;
        objc_setAssociatedObject(mask, KyoTokRingIsOursKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(targetLayer, KyoTokRingOverlayLayerKey, mask, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGRect strokeRect = CGRectInset(b, lineWidth * 0.5, lineWidth * 0.5);
    mask.frame = b;
    mask.lineWidth = lineWidth;
    mask.lineJoin = kCALineJoinRound;
    mask.lineCap = kCALineCapRound;
    CGPathRef path = KyoTokCopyAvatarShapePath(effective, strokeRect);
    mask.path = path;
    if (path) CGPathRelease(path);
    targetLayer.mask = mask;
    objc_setAssociatedObject(targetLayer, KyoTokAvatarWasCustomKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return mask;
}

static BOOL KyoTokReshapeRingLayer(CALayer *layer, NSString *shapeID, BOOL allowGenericFillMask, NSInteger depth) {
    if (![layer isKindOfClass:[CALayer class]] || depth > 4) return NO;
    if ([objc_getAssociatedObject(layer, KyoTokRingIsOursKey) boolValue]) return NO;
    if ([objc_getAssociatedObject(layer, KyoTokAvatarWasShapedKey) boolValue]) return NO;
    if (layer.hidden || layer.opacity <= 0.01) return NO;

    NSString *effective = shapeID.length ? shapeID : @"circle";
    BOOL isCircle = [effective isEqualToString:@"circle"];
    BOOL shapedAny = NO;

    CGRect b = layer.bounds;
    BOOL square = KyoTokIsSquareAvatarBounds(b);
    CGFloat minDim = MIN(CGRectGetWidth(b), CGRectGetHeight(b));

    [CATransaction begin];
    [CATransaction setDisableActions:YES];

    // Case 1: Native stroked CAShapeLayer ring (most story/live animated rings).
    if (square && [layer isKindOfClass:[CAShapeLayer class]] && KyoTokShapeLayerIsStrokedRing((CAShapeLayer *)layer)) {
        CAShapeLayer *shape = (CAShapeLayer *)layer;
        if (!isCircle && shape.strokeEnd <= 0.01 && shape.strokeStart <= 0.01) {
            [CATransaction commit];
            return NO;
        }
        if (isCircle) {
            KyoTokRestoreStrokedShapeLayer(shape);
        } else {
            CGFloat lw = KyoTokAdaptiveRingLineWidth(minDim, shape.lineWidth);
            NSString *cacheKey = [NSString stringWithFormat:@"s|%@|%.1f|%.1f|%.1f", effective, b.size.width, b.size.height, lw];
            NSString *lastKey = objc_getAssociatedObject(shape, KyoTokRingLastKey);
            UIBezierPath *appliedPath = objc_getAssociatedObject(shape, KyoTokRingAppliedPathKey);
            BOOL pathStillMatches = (appliedPath && shape.path && CGPathEqualToPath(shape.path, appliedPath.CGPath));
            if (![lastKey isEqualToString:cacheKey] ||
                ![shape.lineJoin isEqualToString:kCALineJoinRound] ||
                !pathStillMatches) {
                KyoTokApplyPathToStrokedShapeLayer(shape, effective, b, lw);
                objc_setAssociatedObject(shape, KyoTokRingLastKey, cacheKey, OBJC_ASSOCIATION_COPY_NONATOMIC);
            }
        }
        [KyoTokActiveStoryRingLayers() addObject:shape];
        shapedAny = YES;
    }
    // Case 2: CAGradientLayer ring (either masked by a stroked CAShapeLayer or full circle cutout).
    else if (square && [layer isKindOfClass:[CAGradientLayer class]]) {
        CAGradientLayer *grad = (CAGradientLayer *)layer;
        if (!isCircle && grad.mask) {
            if (grad.mask.hidden || grad.mask.opacity <= 0.05) {
                [CATransaction commit];
                return NO;
            }
            if ([grad.mask isKindOfClass:[CAShapeLayer class]] &&
                ![objc_getAssociatedObject(grad.mask, KyoTokRingIsOursKey) boolValue]) {
                CAShapeLayer *ms = (CAShapeLayer *)grad.mask;
                BOOL msHasFill = KyoTokColorIsOpaqueEnough(ms.fillColor);
                if (!msHasFill && ms.strokeEnd <= 0.01) {
                    [CATransaction commit];
                    return NO;
                }
            }
        }
        if ([grad.mask isKindOfClass:[CAShapeLayer class]] &&
            ![objc_getAssociatedObject(grad.mask, KyoTokRingIsOursKey) boolValue] &&
            KyoTokShapeLayerIsStrokedRing((CAShapeLayer *)grad.mask)) {
            CAShapeLayer *maskShape = (CAShapeLayer *)grad.mask;
            if (isCircle) {
                KyoTokRestoreStrokedShapeLayer(maskShape);
            } else {
                CGRect mb = CGRectIsEmpty(maskShape.bounds) ? b : maskShape.bounds;
                CGFloat lw = KyoTokAdaptiveRingLineWidth(MIN(mb.size.width, mb.size.height), maskShape.lineWidth);
                NSString *cacheKey = [NSString stringWithFormat:@"gm|%@|%.1f|%.1f|%.1f", effective, mb.size.width, mb.size.height, lw];
                NSString *lastKey = objc_getAssociatedObject(maskShape, KyoTokRingLastKey);
                UIBezierPath *appliedPath = objc_getAssociatedObject(maskShape, KyoTokRingAppliedPathKey);
                BOOL pathStillMatches = (appliedPath && maskShape.path && CGPathEqualToPath(maskShape.path, appliedPath.CGPath));
                if (![lastKey isEqualToString:cacheKey] || grad.mask != maskShape || !pathStillMatches) {
                    KyoTokApplyPathToStrokedShapeLayer(maskShape, effective, mb, lw);
                    objc_setAssociatedObject(maskShape, KyoTokRingLastKey, cacheKey, OBJC_ASSOCIATION_COPY_NONATOMIC);
                }
            }
            [KyoTokActiveStoryRingLayers() addObject:grad];
            shapedAny = YES;
        } else if (allowGenericFillMask ||
                   [objc_getAssociatedObject(grad, KyoTokAvatarWasCustomKey) boolValue] ||
                   grad.cornerRadius >= minDim * 0.35 ||
                   grad.mask != nil) {
            if (isCircle) {
                if ([objc_getAssociatedObject(grad, KyoTokAvatarWasCustomKey) boolValue]) {
                    grad.mask = objc_getAssociatedObject(grad, KyoTokRingOrigMaskKey);
                    objc_setAssociatedObject(grad, KyoTokAvatarWasCustomKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                    objc_setAssociatedObject(grad, KyoTokRingLastKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
                }
            } else {
                CGFloat lw = KyoTokAdaptiveRingLineWidth(minDim, 0.0);
                NSString *cacheKey = [NSString stringWithFormat:@"gf|%@|%.1f|%.1f|%.1f", effective, b.size.width, b.size.height, lw];
                NSString *lastKey = objc_getAssociatedObject(grad, KyoTokRingLastKey);
                CAShapeLayer *ourMask = objc_getAssociatedObject(grad, KyoTokRingOverlayLayerKey);
                if (![lastKey isEqualToString:cacheKey] || !ourMask || grad.mask != ourMask) {
                    KyoTokEnsureOurRingShapeMask(grad, effective, lw);
                    objc_setAssociatedObject(grad, KyoTokRingLastKey, cacheKey, OBJC_ASSOCIATION_COPY_NONATOMIC);
                }
            }
            [KyoTokActiveStoryRingLayers() addObject:grad];
            shapedAny = YES;
        }
    }
    // Case 3: Solid circular borderWidth ring (e.g. border or innerBorder layer).
    else if (square && (layer.borderWidth > 0.4 || [objc_getAssociatedObject(layer, KyoTokAvatarOrigBorderWidthKey) doubleValue] > 0.4) &&
             (layer.cornerRadius >= minDim * 0.35 || [objc_getAssociatedObject(layer, KyoTokAvatarWasCustomKey) boolValue])) {
        CAShapeLayer *overlay = objc_getAssociatedObject(layer, KyoTokRingOverlayLayerKey);
        NSNumber *origBW = objc_getAssociatedObject(layer, KyoTokAvatarOrigBorderWidthKey);
        if (isCircle) {
            if (overlay) {
                [overlay removeFromSuperlayer];
                objc_setAssociatedObject(layer, KyoTokRingOverlayLayerKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            if (origBW) {
                layer.borderWidth = origBW.doubleValue;
                objc_setAssociatedObject(layer, KyoTokAvatarOrigBorderWidthKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            objc_setAssociatedObject(layer, KyoTokAvatarWasCustomKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(layer, KyoTokRingLastKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
        } else {
            CGFloat nativeBW = origBW ? origBW.doubleValue : layer.borderWidth;
            if (!origBW) {
                objc_setAssociatedObject(layer, KyoTokAvatarOrigBorderWidthKey, @(nativeBW),
                                         OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            layer.borderWidth = 0.0;
            if (!overlay) {
                overlay = [CAShapeLayer layer];
                overlay.fillColor = [UIColor clearColor].CGColor;
                objc_setAssociatedObject(overlay, KyoTokRingIsOursKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                objc_setAssociatedObject(layer, KyoTokRingOverlayLayerKey, overlay, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            if (overlay.superlayer != layer) {
                [layer addSublayer:overlay];
            }
            CGFloat lw = KyoTokAdaptiveRingLineWidth(minDim, nativeBW);
            CGRect strokeRect = CGRectInset(b, lw * 0.5, lw * 0.5);
            overlay.frame = b;
            overlay.strokeColor = layer.borderColor ?: [UIColor colorWithWhite:1.0 alpha:0.9].CGColor;
            overlay.lineWidth = lw;
            overlay.lineJoin = kCALineJoinRound;
            overlay.lineCap = kCALineCapRound;
            CGPathRef path = KyoTokCopyAvatarShapePath(effective, strokeRect);
            overlay.path = path;
            if (path) CGPathRelease(path);
            objc_setAssociatedObject(layer, KyoTokAvatarWasCustomKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        [KyoTokActiveStoryRingLayers() addObject:layer];
        shapedAny = YES;
    }

    // Recurse into sublayers to catch nested CAGradientLayer/CAShapeLayer rings.
    if (!shapedAny && layer.sublayers.count > 0) {
        NSArray<CALayer *> *subs = [layer.sublayers copy];
        for (CALayer *sub in subs) {
            if (KyoTokReshapeRingLayer(sub, shapeID, allowGenericFillMask, depth + 1)) {
                shapedAny = YES;
            }
        }
    }

    [CATransaction commit];
    return shapedAny;
}

static void KyoTokApplyFallbackGradientRingForView(UIView *ringView, NSString *shapeID) {
    if (![ringView isKindOfClass:[UIView class]]) return;
    UIView *parent = ringView.superview;
    if (!parent) return;
    CGRect frameInParent = ringView.frame;
    if (!KyoTokIsSquareAvatarBounds(frameInParent)) return;

    NSString *effective = shapeID.length ? shapeID : @"circle";
    BOOL isCircle = [effective isEqualToString:@"circle"];
    CAGradientLayer *fallback = objc_getAssociatedObject(ringView, KyoTokRingFallbackGradKey);
    BOOL hiddenByUs = [objc_getAssociatedObject(ringView, KyoTokRingHiddenByUsKey) boolValue];

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (isCircle) {
        if (fallback) {
            fallback.hidden = YES;
        }
        if (hiddenByUs) {
            ringView.hidden = NO;
            objc_setAssociatedObject(ringView, KyoTokRingHiddenByUsKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    } else {
        // Only replace a ring image view that actually displays visible ring content.
        BOOL hasImage = (ringView.layer.contents != nil);
        if ([ringView isKindOfClass:[UIImageView class]]) {
            UIImageView *iv = (UIImageView *)ringView;
            hasImage = (iv.image != nil || iv.layer.contents != nil);
        }
        BOOL wasVisible = (!ringView.hidden && ringView.alpha > 0.05) || hiddenByUs;
        if (!wasVisible || (!hasImage && !hiddenByUs)) {
            if (fallback) fallback.hidden = YES;
            [CATransaction commit];
            return;
        }
        if (!fallback) {
            fallback = [CAGradientLayer layer];
            fallback.startPoint = CGPointMake(0.0, 0.0);
            fallback.endPoint = CGPointMake(1.0, 1.0);
            fallback.colors = @[
                (id)[UIColor colorWithRed:0.082 green:0.467 blue:0.922 alpha:1.0].CGColor,
                (id)[UIColor colorWithRed:0.059 green:0.784 blue:0.918 alpha:1.0].CGColor,
                (id)[UIColor colorWithRed:0.000 green:0.820 blue:0.565 alpha:1.0].CGColor,
            ];
            fallback.locations = @[ @0.0, @0.48, @1.0 ];
            objc_setAssociatedObject(fallback, KyoTokRingIsOursKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(ringView, KyoTokRingFallbackGradKey, fallback, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (fallback.superlayer != parent.layer) {
            NSUInteger idx = [parent.layer.sublayers indexOfObject:ringView.layer];
            if (idx != NSNotFound) {
                [parent.layer insertSublayer:fallback atIndex:(unsigned int)idx];
            } else {
                [parent.layer addSublayer:fallback];
            }
        }
        CGFloat minDim = MIN(CGRectGetWidth(frameInParent), CGRectGetHeight(frameInParent));
        CGFloat lw = KyoTokAdaptiveRingLineWidth(minDim, 0.0);
        fallback.hidden = NO;
        fallback.frame = frameInParent;
        fallback.zPosition = ringView.layer.zPosition;
        KyoTokEnsureOurRingShapeMask(fallback, effective, lw);

        if (!ringView.hidden) {
            ringView.hidden = YES;
            objc_setAssociatedObject(ringView, KyoTokRingHiddenByUsKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
    [CATransaction commit];
    [KyoTokActiveStoryRingViews() addObject:ringView];
}

static BOOL KyoTokLayerHasVisibleContent(CALayer *sl) {
    if (!sl) return NO;
    if (sl.mask) {
        if (sl.mask.hidden || sl.mask.opacity <= 0.05) return NO;
        if ([sl.mask isKindOfClass:[CAShapeLayer class]] &&
            ![objc_getAssociatedObject(sl.mask, KyoTokRingIsOursKey) boolValue]) {
            CAShapeLayer *ms = (CAShapeLayer *)sl.mask;
            if (!KyoTokColorIsOpaqueEnough(ms.fillColor) && ms.strokeEnd <= 0.01) {
                return NO;
            }
        }
    }
    if (sl.contents != nil) return YES;
    if (sl.backgroundColor && CGColorGetAlpha(sl.backgroundColor) > 0.05) return YES;
    if (sl.borderWidth > 0.4 && KyoTokColorIsOpaqueEnough(sl.borderColor)) return YES;
    if ([sl isKindOfClass:[CAGradientLayer class]]) {
        return ((CAGradientLayer *)sl).colors.count > 0;
    }
    if ([sl isKindOfClass:[CAShapeLayer class]]) {
        CAShapeLayer *sh = (CAShapeLayer *)sl;
        BOOL hasStroke = sh.lineWidth > 0.4 && KyoTokColorIsOpaqueEnough(sh.strokeColor) && sh.strokeEnd > 0.01;
        BOOL hasFill = KyoTokColorIsOpaqueEnough(sh.fillColor);
        return hasStroke || hasFill;
    }
    return NO;
}

typedef NS_ENUM(NSInteger, KyoTokRingImageKind) {
    KyoTokRingImageNone = 0,
    KyoTokRingImageColored,
    KyoTokRingImageNeutralWhite,
    KyoTokRingImageNeutralDark,
};

typedef struct {
    KyoTokRingImageKind kind;
    int opaqueCount;
    int coloredCount;
    int whiteCount;
    CGFloat r0, g0, b0;
    CGFloat r1, g1, b1;
    CGFloat r2, g2, b2;
    BOOL hasBucket0;
    BOOL hasBucket1;
    BOOL hasBucket2;
} KyoTokRingImageSample;

static KyoTokRingImageSample KyoTokSampleRingLayerImage(CALayer *sl) {
    KyoTokRingImageSample s;
    memset(&s, 0, sizeof(s));
    if (!sl || !sl.contents) return s;
    CFTypeRef ref = (__bridge CFTypeRef)sl.contents;
    if (CFGetTypeID(ref) != CGImageGetTypeID()) return s;
    CGImageRef img = (CGImageRef)ref;

    const size_t dim = 16;
    uint8_t buf[16 * 16 * 4];
    memset(buf, 0, sizeof(buf));
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    if (!cs) return s;
    CGContextRef ctx = CGBitmapContextCreate(buf, dim, dim, 8, dim * 4, cs,
                                             kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(cs);
    if (!ctx) return s;
    CGContextDrawImage(ctx, CGRectMake(0.0, 0.0, (CGFloat)dim, (CGFloat)dim), img);
    CGContextRelease(ctx);

    double sumR[3] = {0}, sumG[3] = {0}, sumB[3] = {0};
    int cnt[3] = {0};
    for (size_t y = 0; y < dim; y++) {
        for (size_t x = 0; x < dim; x++) {
            size_t idx = (y * dim + x) * 4;
            uint8_t a = buf[idx + 3];
            if (a < 36) continue;
            s.opaqueCount++;
            // Un-premultiply RGB so saturation & brightness checks stay accurate on thin anti-aliased strokes.
            double af = (double)a / 255.0;
            double r = MIN(255.0, (double)buf[idx + 0] / af);
            double g = MIN(255.0, (double)buf[idx + 1] / af);
            double b = MIN(255.0, (double)buf[idx + 2] / af);
            double maxC = MAX(r, MAX(g, b));
            double minC = MIN(r, MIN(g, b));
            if ((maxC - minC) >= 40.0) {
                s.coloredCount++;
                int bucket = (x + y < 12) ? 0 : ((x + y < 20) ? 1 : 2);
                sumR[bucket] += r / 255.0;
                sumG[bucket] += g / 255.0;
                sumB[bucket] += b / 255.0;
                cnt[bucket]++;
            } else if (minC >= 165.0) {
                s.whiteCount++;
            }
        }
    }

    if (s.coloredCount >= 4) {
        s.kind = KyoTokRingImageColored;
        if (cnt[0] > 0) { s.hasBucket0 = YES; s.r0 = sumR[0] / cnt[0]; s.g0 = sumG[0] / cnt[0]; s.b0 = sumB[0] / cnt[0]; }
        if (cnt[1] > 0) { s.hasBucket1 = YES; s.r1 = sumR[1] / cnt[1]; s.g1 = sumG[1] / cnt[1]; s.b1 = sumB[1] / cnt[1]; }
        if (cnt[2] > 0) { s.hasBucket2 = YES; s.r2 = sumR[2] / cnt[2]; s.g2 = sumG[2] / cnt[2]; s.b2 = sumB[2] / cnt[2]; }
    } else if (s.whiteCount >= 4) {
        s.kind = KyoTokRingImageNeutralWhite;
    } else if (s.opaqueCount >= 4) {
        s.kind = KyoTokRingImageNeutralDark;
    }
    return s;
}

static void KyoTokHideNativeSublayer(CALayer *sl) {
    if (!sl || [objc_getAssociatedObject(sl, KyoTokRingIsOursKey) boolValue]) return;
    if (!sl.hidden) {
        sl.hidden = YES;
        objc_setAssociatedObject(sl, KyoTokRingHiddenByUsKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

static void KyoTokRestoreNativeSublayersRecursive(CALayer *layer, NSInteger depth) {
    if (!layer || depth > 4) return;
    for (CALayer *sl in layer.sublayers) {
        if ([objc_getAssociatedObject(sl, KyoTokRingIsOursKey) boolValue]) continue;
        if ([objc_getAssociatedObject(sl, KyoTokRingHiddenByUsKey) boolValue]) {
            sl.hidden = NO;
            objc_setAssociatedObject(sl, KyoTokRingHiddenByUsKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        KyoTokRestoreNativeSublayersRecursive(sl, depth + 1);
    }
}

static NSInteger KyoTokReshapeRingSublayersOrHide(CALayer *parentLayer,
                                                  NSString *effective,
                                                  NSInteger depth,
                                                  BOOL *outHadVisibleUnreshaped,
                                                  KyoTokRingImageSample *outBestSample) {
    if (!parentLayer || depth > 3) return 0;
    NSInteger reshapedCount = 0;
    for (CALayer *sl in [parentLayer.sublayers copy]) {
        if ([objc_getAssociatedObject(sl, KyoTokRingIsOursKey) boolValue]) continue;
        if ([objc_getAssociatedObject(sl, KyoTokAvatarWasShapedKey) boolValue]) continue;
        BOOL hiddenByUs = [objc_getAssociatedObject(sl, KyoTokRingHiddenByUsKey) boolValue];
        BOOL wasVisible = (!sl.hidden && sl.opacity > 0.05) || hiddenByUs;
        BOOL isDirectRing = [sl isKindOfClass:[CAShapeLayer class]] ||
                            [sl isKindOfClass:[CAGradientLayer class]] ||
                            (sl.borderWidth > 0.4) ||
                            ([objc_getAssociatedObject(sl, KyoTokAvatarOrigBorderWidthKey) doubleValue] > 0.4);
        if (isDirectRing) {
            if (wasVisible && KyoTokReshapeRingLayer(sl, effective, YES, 0)) {
                if (hiddenByUs) {
                    sl.hidden = NO;
                    objc_setAssociatedObject(sl, KyoTokRingHiddenByUsKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                }
                reshapedCount++;
            } else if (wasVisible && KyoTokLayerHasVisibleContent(sl)) {
                if (outHadVisibleUnreshaped) *outHadVisibleUnreshaped = YES;
                KyoTokHideNativeSublayer(sl);
            }
        } else if (sl.sublayers.count > 0) {
            BOOL childVisibleUnreshaped = NO;
            NSInteger childReshaped = KyoTokReshapeRingSublayersOrHide(sl, effective, depth + 1, &childVisibleUnreshaped, outBestSample);
            if (childReshaped > 0) {
                if (hiddenByUs) {
                    sl.hidden = NO;
                    objc_setAssociatedObject(sl, KyoTokRingHiddenByUsKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                }
                if (sl.cornerRadius > 0.0) {
                    sl.cornerRadius = 0.0;
                    sl.masksToBounds = NO;
                }
                reshapedCount += childReshaped;
            } else if (wasVisible && (childVisibleUnreshaped || KyoTokLayerHasVisibleContent(sl))) {
                if (outHadVisibleUnreshaped) *outHadVisibleUnreshaped = YES;
                KyoTokHideNativeSublayer(sl);
            }
        } else if (wasVisible && KyoTokLayerHasVisibleContent(sl)) {
            if (sl.contents != nil) {
                KyoTokRingImageSample sample = KyoTokSampleRingLayerImage(sl);
                if (sample.kind == KyoTokRingImageNone) {
                    // Transparent placeholder bitmap — hide without synthesizing a story ring.
                    KyoTokHideNativeSublayer(sl);
                    continue;
                }
                if (outBestSample) {
                    if (sample.kind == KyoTokRingImageColored ||
                        outBestSample->kind == KyoTokRingImageNone ||
                        (outBestSample->kind == KyoTokRingImageNeutralDark && sample.kind == KyoTokRingImageNeutralWhite)) {
                        *outBestSample = sample;
                    }
                }
            }
            if (outHadVisibleUnreshaped) *outHadVisibleUnreshaped = YES;
            KyoTokHideNativeSublayer(sl);
        }
    }
    return reshapedCount;
}

static void KyoTokApplyShapeToAvatarRingView(UIView *ringView, NSString *shapeID) {
    if (![ringView isKindOfClass:[UIView class]]) return;
    [KyoTokActiveStoryRingViews() addObject:ringView];

    CALayer *ringLayer = ringView.layer;
    BOOL hiddenByOldBuild = [objc_getAssociatedObject(ringLayer, KyoTokBorderHiddenByShapeKey) boolValue];
    if (hiddenByOldBuild) {
        ringLayer.hidden = NO;
        objc_setAssociatedObject(ringLayer, KyoTokBorderHiddenByShapeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    CGRect b = ringView.bounds;
    if (!KyoTokIsSquareAvatarBounds(b)) return;

    NSString *effective = shapeID.length ? shapeID : @"circle";
    BOOL isCircle = [effective isEqualToString:@"circle"];
    CAGradientLayer *fallback = objc_getAssociatedObject(ringView, KyoTokRingFallbackGradKey);

    if (ringView.hidden || ringView.alpha <= 0.05) {
        if (fallback) fallback.hidden = YES;
        return;
    }

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (isCircle) {
        if (fallback) fallback.hidden = YES;
        KyoTokRestoreNativeSublayersRecursive(ringLayer, 0);
        KyoTokReshapeRingLayer(ringLayer, @"circle", YES, 0);
        if (objc_getAssociatedObject(ringLayer, KyoTokAvatarWasCustomKey)) {
            ringLayer.cornerRadius = 0.0;
            objc_setAssociatedObject(ringLayer, KyoTokAvatarWasCustomKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    } else {
        if (ringLayer.cornerRadius > 0.0) {
            ringLayer.cornerRadius = 0.0;
        }
        ringLayer.masksToBounds = NO;
        BOOL hadVisibleUnreshaped = NO;
        KyoTokRingImageSample sample;
        memset(&sample, 0, sizeof(sample));
        NSInteger reshapedCount = KyoTokReshapeRingSublayersOrHide(ringLayer, effective, 0, &hadVisibleUnreshaped, &sample);
        // Also reshape ringLayer itself if its own class is CAShapeLayer/CAGradientLayer or has borderWidth.
        if (reshapedCount == 0 &&
            ([ringLayer isKindOfClass:[CAShapeLayer class]] ||
             [ringLayer isKindOfClass:[CAGradientLayer class]] ||
             ringLayer.borderWidth > 0.4 ||
             [objc_getAssociatedObject(ringLayer, KyoTokAvatarOrigBorderWidthKey) doubleValue] > 0.4)) {
            if (KyoTokReshapeRingLayer(ringLayer, effective, YES, 0)) {
                reshapedCount++;
            }
        }
        // Only display fallback gradient/white border when visible native ring content existed.
        BOOL showFallback = (reshapedCount == 0 && hadVisibleUnreshaped &&
                             (sample.kind == KyoTokRingImageColored || sample.kind == KyoTokRingImageNeutralWhite));
        if (!showFallback) {
            if (fallback) fallback.hidden = YES;
        } else {
            if (!fallback) {
                fallback = [CAGradientLayer layer];
                fallback.startPoint = CGPointMake(0.0, 0.0);
                fallback.endPoint = CGPointMake(1.0, 1.0);
                fallback.locations = @[ @0.0, @0.48, @1.0 ];
                objc_setAssociatedObject(fallback, KyoTokRingIsOursKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                objc_setAssociatedObject(ringView, KyoTokRingFallbackGradKey, fallback, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            CGFloat minDim = MIN(CGRectGetWidth(b), CGRectGetHeight(b));
            CGFloat lw = KyoTokAdaptiveRingLineWidth(minDim, 0.0);
            if (sample.kind == KyoTokRingImageColored) {
                UIColor *c0 = sample.hasBucket0
                    ? [UIColor colorWithRed:sample.r0 green:sample.g0 blue:sample.b0 alpha:1.0]
                    : [UIColor colorWithRed:0.082 green:0.467 blue:0.922 alpha:1.0];
                UIColor *c2 = sample.hasBucket2
                    ? [UIColor colorWithRed:sample.r2 green:sample.g2 blue:sample.b2 alpha:1.0]
                    : [UIColor colorWithRed:0.000 green:0.820 blue:0.565 alpha:1.0];
                UIColor *c1 = sample.hasBucket1
                    ? [UIColor colorWithRed:sample.r1 green:sample.g1 blue:sample.b1 alpha:1.0]
                    : [UIColor colorWithRed:(sample.hasBucket0 ? sample.r0 : 0.059)
                                      green:(sample.hasBucket0 ? sample.g0 : 0.784)
                                       blue:(sample.hasBucket0 ? sample.b0 : 0.918)
                                      alpha:1.0];
                fallback.colors = @[ (id)c0.CGColor, (id)c1.CGColor, (id)c2.CGColor ];
            } else {
                // Plain white feed avatar border (author has no active story).
                UIColor *rim = [UIColor colorWithWhite:1.0 alpha:0.90];
                fallback.colors = @[ (id)rim.CGColor, (id)rim.CGColor, (id)rim.CGColor ];
                lw = MAX(1.2, MIN(1.7, minDim * 0.028));
            }
            if (fallback.superlayer != ringLayer) {
                [ringLayer addSublayer:fallback];
            }
            fallback.hidden = NO;
            fallback.frame = b;
            KyoTokEnsureOurRingShapeMask(fallback, effective, lw);
        }
        static int feedRingLogs = 0;
        if (feedRingLogs < 6 && CGRectGetWidth(b) >= 36.0 && CGRectGetWidth(b) < 80.0 &&
            (reshapedCount > 0 || showFallback || hadVisibleUnreshaped)) {
            feedRingLogs++;
            os_log(OS_LOG_DEFAULT,
                   "KyoTok feedRing(%gx%g) shape=%{public}@ rc=%ld fb=%d kind=%ld op=%d col=%d wht=%d",
                   CGRectGetWidth(b), CGRectGetHeight(b), effective,
                   (long)reshapedCount, showFallback, (long)sample.kind,
                   sample.opaqueCount, sample.coloredCount, sample.whiteCount);
        }
    }
    [CATransaction commit];
}

static void KyoTokUpdateAvatarBorderLayer(CALayer *layer, NSString *shapeID) {
    if (![layer isKindOfClass:[CALayer class]]) return;
    id delegate = layer.delegate;
    if ([delegate isKindOfClass:[UIView class]] &&
        KyoTokIsRingClassName(NSStringFromClass([delegate class]))) {
        KyoTokApplyShapeToAvatarRingView((UIView *)delegate, shapeID);
        return;
    }
    if (KyoTokReshapeRingLayer(layer, shapeID, YES, 0)) {
        return;
    }
    NSString *effectiveCheck = shapeID.length ? shapeID : @"circle";
    if (![effectiveCheck isEqualToString:@"circle"] && layer.sublayers.count > 0) {
        if (KyoTokReshapeRingSublayersOrHide(layer, effectiveCheck, 0, NULL, NULL) > 0) {
            return;
        }
    }
    // Check if owner view is a pre-rendered circular ring UIImageView.
    if ([delegate isKindOfClass:[UIView class]]) {
        UIView *owner = (UIView *)delegate;
        if ([owner isKindOfClass:[UIImageView class]] && KyoTokIsSquareAvatarBounds(owner.bounds)) {
            KyoTokApplyFallbackGradientRingForView(owner, shapeID);
            return;
        }
    }
    // Otherwise reshape rounded solid border or hide plain circular ring behind polygon/wavy avatars.
    NSString *effective = shapeID.length ? shapeID : @"circle";
    BOOL hideForPolygon = KyoTokShapeNeedsMaskLayer(effective);
    BOOL hiddenByUs = [objc_getAssociatedObject(layer, KyoTokBorderHiddenByShapeKey) boolValue];

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (hideForPolygon) {
        if (!layer.hidden) {
            layer.hidden = YES;
            objc_setAssociatedObject(layer, KyoTokBorderHiddenByShapeKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    } else {
        if (hiddenByUs) {
            layer.hidden = NO;
            objc_setAssociatedObject(layer, KyoTokBorderHiddenByShapeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        CGRect b = layer.bounds;
        if (KyoTokIsSquareAvatarBounds(b)) {
            CGFloat minDim = MIN(CGRectGetWidth(b), CGRectGetHeight(b));
            if ([effective isEqualToString:@"circle"]) {
                if (hiddenByUs || objc_getAssociatedObject(layer, KyoTokAvatarWasCustomKey)) {
                    layer.cornerCurve = kCACornerCurveCircular;
                    layer.cornerRadius = minDim * 0.5;
                }
            } else {
                CGFloat factor = [effective isEqualToString:@"squircle"] ? 0.30 : 0.18;
                layer.cornerCurve = kCACornerCurveContinuous;
                layer.cornerRadius = minDim * factor;
                objc_setAssociatedObject(layer, KyoTokAvatarWasCustomKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }
    }
    [CATransaction commit];
}

static void KyoTokApplyAvatarShapeInsideContainer(UIView *root, NSString *shapeID, NSInteger depth);

static void KyoTokApplyAvatarShapeToStoryView(TTKStoryAvatarView *storyView, NSString *shapeID) {
    if (!storyView) return;
    if ([storyView respondsToSelector:@selector(contentView)]) {
        UIView *content = [storyView contentView];
        if ([content isKindOfClass:[UIView class]]) {
            [KyoTokActiveAvatarViews() addObject:content];
            KyoTokApplyAvatarShapeToView(content, shapeID);
            for (UIView *sub in content.subviews) {
                if (sub != storyView) {
                    KyoTokApplyAvatarShapeInsideContainer(sub, shapeID, 1);
                }
            }
        }
    }
    UIView *border = [storyView respondsToSelector:@selector(border)] ? [storyView border] : nil;
    UIView *inner = [storyView respondsToSelector:@selector(innerBorder)] ? [storyView innerBorder] : nil;
    if ([border isKindOfClass:[UIView class]]) {
        [KyoTokActiveStoryRingViews() addObject:border];
        KyoTokUpdateAvatarBorderLayer(border.layer, shapeID);
    }
    if ([inner isKindOfClass:[UIView class]]) {
        [KyoTokActiveStoryRingViews() addObject:inner];
        // Inner cutout ring should match the avatar silhouette cleanly instead of hiding.
        if (!KyoTokReshapeRingLayer(inner.layer, shapeID, NO, 0)) {
            KyoTokApplyAvatarShapeToView(inner, shapeID);
        }
    }
    // Also inspect direct sublayers of storyView.layer (in case TikTok draws the ring without a UIView wrapper).
    for (CALayer *subLayer in [storyView.layer.sublayers copy]) {
        if (subLayer != border.layer && subLayer != inner.layer) {
            KyoTokReshapeRingLayer(subLayer, shapeID, NO, 0);
        }
    }
    // Catch any sibling ring subview inside storyView not exposed via -border.
    for (UIView *sub in storyView.subviews) {
        if (sub == border || sub == inner ||
            ([storyView respondsToSelector:@selector(contentView)] && sub == [storyView contentView])) {
            continue;
        }
        NSString *subCls = NSStringFromClass([sub class]);
        if (KyoTokIsRingClassName(subCls)) {
            [KyoTokActiveStoryRingViews() addObject:sub];
            KyoTokUpdateAvatarBorderLayer(sub.layer, shapeID);
        } else {
            KyoTokReshapeRingLayer(sub.layer, shapeID, NO, 0);
        }
    }
}

static void KyoTokApplyAvatarShapeToCommentView(TTKCommentAvatarView *commentView, NSString *shapeID) {
    if (!commentView) return;
    Class avatarCls = KyoTokTTKAvatarAvatarViewClass();
    for (UIView *sub in commentView.subviews) {
        NSString *subCls = NSStringFromClass([sub class]);
        if (KyoTokIsRingClassName(subCls)) {
            [KyoTokActiveStoryRingViews() addObject:sub];
            KyoTokUpdateAvatarBorderLayer(sub.layer, shapeID);
            continue;
        }
        BOOL match = ([sub isKindOfClass:[UIImageView class]] ||
                      (avatarCls && [sub isKindOfClass:avatarCls])) &&
                     KyoTokIsSquareAvatarBounds(sub.bounds);
        if (match) {
            [KyoTokActiveAvatarViews() addObject:sub];
            KyoTokApplyAvatarShapeToView(sub, shapeID);
        } else {
            KyoTokReshapeRingLayer(sub.layer, shapeID, NO, 0);
        }
        for (UIView *deep in sub.subviews) {
            BOOL deepMatch = ([deep isKindOfClass:[UIImageView class]] ||
                              (avatarCls && [deep isKindOfClass:avatarCls])) &&
                             KyoTokIsSquareAvatarBounds(deep.bounds);
            if (deepMatch) {
                [KyoTokActiveAvatarViews() addObject:deep];
                KyoTokApplyAvatarShapeToView(deep, shapeID);
            }
        }
    }
    if ([commentView respondsToSelector:@selector(borderLayer)]) {
        CALayer *borderLayer = [commentView borderLayer];
        if (borderLayer && ((!borderLayer.hidden && borderLayer.opacity > 0.05) ||
                            [objc_getAssociatedObject(borderLayer, KyoTokBorderHiddenByShapeKey) boolValue] ||
                            [objc_getAssociatedObject(borderLayer, KyoTokAvatarWasCustomKey) boolValue])) {
            [KyoTokActiveStoryRingLayers() addObject:borderLayer];
            KyoTokUpdateAvatarBorderLayer(borderLayer, shapeID);
        }
    }
}

static void KyoTokApplyAvatarShapeInsideContainer(UIView *root, NSString *shapeID, NSInteger depth) {
    if (![root isKindOfClass:[UIView class]] || depth > 7) return;
    NSString *clsName = NSStringFromClass([root class]);
    if (KyoTokIsAvatarExcludedClass(clsName)) return;

    if ([root isKindOfClass:%c(TTKStoryAvatarView)]) {
        [KyoTokActiveStoryAvatarViews() addObject:(TTKStoryAvatarView *)root];
        KyoTokApplyAvatarShapeToStoryView((TTKStoryAvatarView *)root, shapeID);
        return;
    }

    if (KyoTokIsRingClassName(clsName)) {
        [KyoTokActiveStoryRingViews() addObject:root];
        KyoTokUpdateAvatarBorderLayer(root.layer, shapeID);
        return;
    }

    Class avatarCls = KyoTokTTKAvatarAvatarViewClass();
    BOOL isAvatarClass = (avatarCls && [root isKindOfClass:avatarCls]) ||
                         [clsName containsString:@"Avatar"];
    BOOL isSquare = KyoTokIsSquareAvatarBounds(root.bounds);
    CGFloat minDim = MIN(CGRectGetWidth(root.bounds), CGRectGetHeight(root.bounds));

    // Check if root.layer itself or any nested sublayer is a stroked CAShapeLayer / CAGradientLayer ring.
    if (isSquare && ![root isKindOfClass:[UIImageView class]] &&
        ![objc_getAssociatedObject(root.layer, KyoTokAvatarWasShapedKey) boolValue]) {
        BOOL parentClipsCircle = (root.layer.masksToBounds && root.layer.cornerRadius >= minDim * 0.35);
        if ([root.layer isKindOfClass:[CAShapeLayer class]] ||
            [root.layer isKindOfClass:[CAGradientLayer class]]) {
            if (KyoTokReshapeRingLayer(root.layer, shapeID, parentClipsCircle, 0)) {
                [KyoTokActiveStoryRingViews() addObject:root];
                return;
            }
        }
        for (CALayer *subLayer in [root.layer.sublayers copy]) {
            if (![subLayer.delegate isKindOfClass:[UIView class]]) {
                if (KyoTokReshapeRingLayer(subLayer, shapeID, parentClipsCircle, 0)) {
                    [KyoTokActiveStoryRingViews() addObject:root];
                }
            }
        }
    }

    // Track named avatar views even before Auto Layout resolves non-zero bounds.
    if (isAvatarClass && !KyoTokViewHasOverlayBadgeChild(root)) {
        [KyoTokActiveAvatarViews() addObject:root];
        if (isSquare) {
            KyoTokApplyAvatarShapeToView(root, shapeID);
        }
    } else if (isSquare && minDim >= 40.0 && !KyoTokViewHasOverlayBadgeChild(root)) {
        BOOL isImage = [root isKindOfClass:[UIImageView class]];
        BOOL isCircularClipWrap = (root.layer.masksToBounds &&
                                   root.layer.cornerRadius >= minDim * 0.35 &&
                                   root.subviews.count > 0);
        if (isImage || isCircularClipWrap) {
            [KyoTokActiveAvatarViews() addObject:root];
            KyoTokApplyAvatarShapeToView(root, shapeID);
        } else if (root.subviews.count == 0 && (root.layer.borderWidth > 0.0 ||
                   [objc_getAssociatedObject(root.layer, KyoTokAvatarOrigBorderWidthKey) doubleValue] > 0.0)) {
            [KyoTokActiveStoryRingViews() addObject:root];
            KyoTokUpdateAvatarBorderLayer(root.layer, shapeID);
            return;
        }
    }

    for (UIView *sub in root.subviews) {
        KyoTokApplyAvatarShapeInsideContainer(sub, shapeID, depth + 1);
    }
}

static void KyoTokApplyProfileAvatarComponent(TTKProfileAvatarNormalComponent *comp, id extraAvatar) {
    if (!comp) return;
    if (![NSThread isMainThread]) {
        __weak TTKProfileAvatarNormalComponent *weakComp = comp;
        __weak id weakExtra = extraAvatar;
        dispatch_async(dispatch_get_main_queue(), ^{
            TTKProfileAvatarNormalComponent *strongComp = weakComp;
            if (strongComp) {
                KyoTokApplyProfileAvatarComponent(strongComp, weakExtra);
            }
        });
        return;
    }
    NSString *shapeID = [KyoTokSettings selectedAvatarShapeID];
    NSMutableArray<UIView *> *candidates = [NSMutableArray array];
    if ([extraAvatar isKindOfClass:[UIView class]]) {
        [candidates addObject:(UIView *)extraAvatar];
    }
    if ([comp respondsToSelector:@selector(avatar)]) {
        UIView *av = [comp avatar];
        if ([av isKindOfClass:[UIView class]] && ![candidates containsObject:av]) {
            [candidates addObject:av];
        }
    }
    if ([comp respondsToSelector:@selector(getCurrentAvatar)]) {
        UIView *cur = [comp getCurrentAvatar];
        if ([cur isKindOfClass:[UIView class]] && ![candidates containsObject:cur]) {
            [candidates addObject:cur];
        }
    }
    for (UIView *v in candidates) {
        KyoTokApplyAvatarShapeInsideContainer(v, shapeID, 0);
        CGFloat baseDim = MAX(CGRectGetWidth(v.bounds), CGRectGetHeight(v.bounds));
        // Walk up to 3 ancestors to catch concentric story rings even inside wider header containers.
        UIView *cur = v;
        for (int hop = 0; hop < 3 && cur.superview; hop++) {
            UIView *parent = cur.superview;
            CGPoint curCenter = CGPointMake(CGRectGetMidX(cur.frame), CGRectGetMidY(cur.frame));
            NSString *pName = NSStringFromClass([parent class]);
            BOOL nameMatch = [pName containsString:@"ProfileAvatar"] ||
                             [pName containsString:@"TTKAvatar"] ||
                             [pName containsString:@"StoryAvatar"];
            CGFloat pMin = MIN(CGRectGetWidth(parent.bounds), CGRectGetHeight(parent.bounds));
            CGFloat pMax = MAX(CGRectGetWidth(parent.bounds), CGRectGetHeight(parent.bounds));
            BOOL compactSquare = (baseDim >= 40.0 && KyoTokIsSquareAvatarBounds(parent.bounds) &&
                                  pMax <= baseDim * 1.45 && pMin >= baseDim * 0.9);
            if (nameMatch || compactSquare) {
                for (CALayer *subLayer in [parent.layer.sublayers copy]) {
                    if (![subLayer.delegate isKindOfClass:[UIView class]]) {
                        KyoTokReshapeRingLayer(subLayer, shapeID, NO, 0);
                    }
                }
            }
            for (UIView *sib in parent.subviews) {
                if (sib == cur || sib.hidden || sib.alpha <= 0.01) continue;
                CGFloat sMin = MIN(CGRectGetWidth(sib.bounds), CGRectGetHeight(sib.bounds));
                CGFloat sMax = MAX(CGRectGetWidth(sib.bounds), CGRectGetHeight(sib.bounds));
                CGPoint sCenter = CGPointMake(CGRectGetMidX(sib.frame), CGRectGetMidY(sib.frame));
                BOOL concentric = (baseDim >= 40.0 && KyoTokIsSquareAvatarBounds(sib.bounds) &&
                                   sMax <= baseDim * 1.38 && sMin >= baseDim * 0.92 &&
                                   hypot(sCenter.x - curCenter.x, sCenter.y - curCenter.y) <= 10.0);
                if (nameMatch || compactSquare || concentric) {
                    KyoTokApplyAvatarShapeInsideContainer(sib, shapeID, 1);
                }
            }
            if (!nameMatch && !compactSquare) break;
            cur = parent;
        }
    }
}

static void KyoTokReshapeConcentricRingsAroundAvatarView(UIView *avatarView, NSString *shapeID) {
    if (![avatarView isKindOfClass:[UIView class]] || !avatarView.superview) return;
    CGFloat baseDim = MAX(CGRectGetWidth(avatarView.bounds), CGRectGetHeight(avatarView.bounds));
    if (baseDim < 24.0) return;
    CGPoint avLocalCenter = CGPointMake(CGRectGetMidX(avatarView.bounds), CGRectGetMidY(avatarView.bounds));

    UIView *cur = avatarView;
    for (int hop = 0; hop < 4 && cur.superview; hop++) {
        UIView *parent = cur.superview;
        CGPoint avCenter = [avatarView convertPoint:avLocalCenter toView:parent];
        NSString *pName = NSStringFromClass([parent class]);
        CGFloat pMin = MIN(CGRectGetWidth(parent.bounds), CGRectGetHeight(parent.bounds));
        CGFloat pMax = MAX(CGRectGetWidth(parent.bounds), CGRectGetHeight(parent.bounds));
        BOOL nameMatch = [pName containsString:@"ProfileAvatar"] ||
                         [pName containsString:@"TTKAvatar"] ||
                         [pName containsString:@"StoryAvatar"] ||
                         [pName containsString:@"CommentAvatar"] ||
                         [pName containsString:@"SocialAvatar"];
        BOOL compactParent = (KyoTokIsSquareAvatarBounds(parent.bounds) &&
                              pMax <= baseDim * 1.65 && pMin >= baseDim * 0.90);

        if (compactParent && ([parent.layer isKindOfClass:[CAShapeLayer class]] ||
                              [parent.layer isKindOfClass:[CAGradientLayer class]])) {
            if (KyoTokReshapeRingLayer(parent.layer, shapeID, YES, 0)) {
                [KyoTokActiveStoryRingViews() addObject:parent];
            }
        }
        for (CALayer *subLayer in [parent.layer.sublayers copy]) {
            if (subLayer == cur.layer || [subLayer.delegate isKindOfClass:[UIView class]]) continue;
            CGFloat lMin = MIN(CGRectGetWidth(subLayer.bounds), CGRectGetHeight(subLayer.bounds));
            CGFloat lMax = MAX(CGRectGetWidth(subLayer.bounds), CGRectGetHeight(subLayer.bounds));
            CGPoint lc = CGPointMake(CGRectGetMidX(subLayer.frame), CGRectGetMidY(subLayer.frame));
            BOOL concentricLayer = (KyoTokIsSquareAvatarBounds(subLayer.bounds) &&
                                    lMax <= baseDim * 1.48 && lMin >= baseDim * 0.90 &&
                                    hypot(lc.x - avCenter.x, lc.y - avCenter.y) <= 14.0);
            if (concentricLayer) {
                BOOL largerBehind = (lMin >= baseDim + 4.0);
                if (KyoTokReshapeRingLayer(subLayer, shapeID, largerBehind, 0)) {
                    [KyoTokActiveStoryRingLayers() addObject:subLayer];
                }
            }
        }

        NSUInteger curIdx = [parent.subviews indexOfObject:cur];
        for (NSUInteger si = 0; si < parent.subviews.count; si++) {
            UIView *sib = parent.subviews[si];
            if (sib == cur || sib.alpha <= 0.01) continue;
            // Keep already-hidden rings tracked so switching back to circle restores them.
            BOOL hiddenByUs = [objc_getAssociatedObject(sib, KyoTokRingHiddenByUsKey) boolValue] ||
                              [objc_getAssociatedObject(sib.layer, KyoTokBorderHiddenByShapeKey) boolValue];
            if (sib.hidden && !hiddenByUs) continue;
            NSString *sName = NSStringFromClass([sib class]);
            if (KyoTokIsAvatarExcludedClass(sName)) continue;

            CGFloat sMin = MIN(CGRectGetWidth(sib.bounds), CGRectGetHeight(sib.bounds));
            CGFloat sMax = MAX(CGRectGetWidth(sib.bounds), CGRectGetHeight(sib.bounds));
            CGPoint sc = CGPointMake(CGRectGetMidX(sib.frame), CGRectGetMidY(sib.frame));
            BOOL concentric = (KyoTokIsSquareAvatarBounds(sib.bounds) &&
                               sMax <= baseDim * 1.48 && sMin >= baseDim * 0.90 &&
                               hypot(sc.x - avCenter.x, sc.y - avCenter.y) <= 14.0);
            if (!concentric) continue;

            BOOL isNamedRing = KyoTokIsRingClassName(sName);
            BOOL behindCur = (curIdx != NSNotFound && si < curIdx) ||
                             (sib.layer.zPosition < cur.layer.zPosition);
            BOOL largerBehindLeaf = (behindCur && sMin >= baseDim + 1.5 && sib.subviews.count == 0);
            if (isNamedRing) {
                [KyoTokActiveStoryRingViews() addObject:sib];
                KyoTokUpdateAvatarBorderLayer(sib.layer, shapeID);
            } else if (![sib isKindOfClass:[UIImageView class]] &&
                       ![objc_getAssociatedObject(sib.layer, KyoTokAvatarWasShapedKey) boolValue]) {
                if (KyoTokReshapeRingLayer(sib.layer, shapeID, largerBehindLeaf, 0)) {
                    [KyoTokActiveStoryRingViews() addObject:sib];
                } else if (largerBehindLeaf && sib.layer.cornerRadius >= sMin * 0.35 &&
                           sib.backgroundColor && CGColorGetAlpha(sib.backgroundColor.CGColor) > 0.05) {
                    // Solid circular halo/cutout view behind avatar.
                    KyoTokApplyAvatarShapeToView(sib, shapeID);
                }
            } else if (largerBehindLeaf && [sib isKindOfClass:[UIImageView class]]) {
                // Pre-rendered circular ring image behind the avatar photo.
                KyoTokApplyFallbackGradientRingForView(sib, shapeID);
            }
        }

        if (!nameMatch && !compactParent) break;
        cur = parent;
    }
}

void KyoTokApplyLiveAvatarShapes(void) {
    NSString *shapeID = [KyoTokSettings selectedAvatarShapeID];
    NSArray<UIView *> *avatars = KyoTokWeakAll(KyoTokActiveAvatarViews());
    for (UIView *v in avatars) {
        KyoTokApplyAvatarShapeToView(v, shapeID);
    }
    for (UIView *v in avatars) {
        CGFloat d = MAX(CGRectGetWidth(v.bounds), CGRectGetHeight(v.bounds));
        if (d >= 28.0 && v.window != nil) {
            KyoTokReshapeConcentricRingsAroundAvatarView(v, shapeID);
        }
    }
    for (TTKStoryAvatarView *sv in KyoTokWeakAll(KyoTokActiveStoryAvatarViews())) {
        KyoTokApplyAvatarShapeToStoryView(sv, shapeID);
    }
    for (TTKCommentAvatarView *cv in KyoTokWeakAll(KyoTokActiveCommentAvatarViews())) {
        KyoTokApplyAvatarShapeToCommentView(cv, shapeID);
    }
    for (CALayer *rl in KyoTokWeakAll(KyoTokActiveStoryRingLayers())) {
        KyoTokReshapeRingLayer(rl, shapeID, NO, 0);
    }
    for (UIView *rv in KyoTokWeakAll(KyoTokActiveStoryRingViews())) {
        KyoTokUpdateAvatarBorderLayer(rv.layer, shapeID);
    }
}


#pragma mark - Visual Polish Hooks (Rounded Covers)

%group VisualHooks

%hook AWEUserWorkCollectionViewCell

- (void)layoutSubviews {
    %orig;
    [KyoTokActiveCoverCells() addObject:self];
    KyoTokApplyRoundedCoverToCell(self, [KyoTokSettings boolForKey:@"rounded_covers"]);
}

- (void)prepareForReuse {
    %orig;
    KyoTokApplyRoundedCoverToCell(self, [KyoTokSettings boolForKey:@"rounded_covers"]);
}

%end

%hook AWEDetailAwemeCollectionViewCell

- (void)layoutSubviews {
    %orig;
    [KyoTokActiveCoverCells() addObject:self];
    KyoTokApplyRoundedCoverToCell(self, [KyoTokSettings boolForKey:@"rounded_covers"]);
}

- (void)prepareForReuse {
    %orig;
    KyoTokApplyRoundedCoverToCell(self, [KyoTokSettings boolForKey:@"rounded_covers"]);
}

%end

%hook BDImageView

- (void)layoutSubviews {
    %orig;
    if (!KyoTokIsSquareAvatarBounds(self.bounds)) return;
    if (KyoTokIsLikelyAvatarBDImageView(self)) {
        NSString *shapeID = [KyoTokSettings selectedAvatarShapeID];
        [KyoTokActiveAvatarViews() addObject:self];
        KyoTokApplyAvatarShapeToView(self, shapeID);
        if (CGRectGetWidth(self.bounds) >= 28.0) {
            KyoTokReshapeConcentricRingsAroundAvatarView(self, shapeID);
        }
    }
}

%end

%hook TTKAvatarRingView

- (void)didMoveToWindow {
    %orig;
    if (self.window) {
        KyoTokApplyShapeToAvatarRingView(self, [KyoTokSettings selectedAvatarShapeID]);
        __weak TTKAvatarRingView *weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            TTKAvatarRingView *strongSelf = weakSelf;
            if (strongSelf && strongSelf.window) {
                KyoTokApplyShapeToAvatarRingView(strongSelf, [KyoTokSettings selectedAvatarShapeID]);
            }
        });
    }
}

- (void)setHidden:(BOOL)hidden {
    %orig(hidden);
    if (hidden) {
        // Reset our per-layer state when TikTok hides/recycles a feed cell so a story-less author never inherits a ring.
        CAGradientLayer *fallback = objc_getAssociatedObject(self, KyoTokRingFallbackGradKey);
        if (fallback) fallback.hidden = YES;
        KyoTokRestoreNativeSublayersRecursive(self.layer, 0);
        return;
    }
    KyoTokApplyShapeToAvatarRingView(self, [KyoTokSettings selectedAvatarShapeID]);
    __weak TTKAvatarRingView *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        TTKAvatarRingView *strongSelf = weakSelf;
        if (strongSelf && !strongSelf.hidden) {
            KyoTokApplyShapeToAvatarRingView(strongSelf, [KyoTokSettings selectedAvatarShapeID]);
        }
    });
}

- (void)setAlpha:(CGFloat)alpha {
    %orig(alpha);
    if (alpha > 0.01 && !self.hidden) {
        KyoTokApplyShapeToAvatarRingView(self, [KyoTokSettings selectedAvatarShapeID]);
    }
}

- (void)setFrame:(CGRect)frame {
    %orig(frame);
    if (!self.hidden) {
        KyoTokApplyShapeToAvatarRingView(self, [KyoTokSettings selectedAvatarShapeID]);
    }
}

- (void)setBounds:(CGRect)bounds {
    %orig(bounds);
    if (!self.hidden) {
        KyoTokApplyShapeToAvatarRingView(self, [KyoTokSettings selectedAvatarShapeID]);
    }
}

- (void)layoutSubviews {
    %orig;
    KyoTokApplyShapeToAvatarRingView(self, [KyoTokSettings selectedAvatarShapeID]);
}

- (void)layoutSublayersOfLayer:(CALayer *)layer {
    %orig(layer);
    if (layer == self.layer || layer.superlayer == self.layer) {
        KyoTokApplyShapeToAvatarRingView(self, [KyoTokSettings selectedAvatarShapeID]);
    }
}

%end

%hook TTKStoryAvatarView

- (void)layoutSubviews {
    %orig;
    [KyoTokActiveStoryAvatarViews() addObject:self];
    KyoTokApplyAvatarShapeToStoryView(self, [KyoTokSettings selectedAvatarShapeID]);
}

- (void)layoutSublayersOfLayer:(CALayer *)layer {
    %orig(layer);
    if (layer == self.layer) {
        [KyoTokActiveStoryAvatarViews() addObject:self];
        KyoTokApplyAvatarShapeToStoryView(self, [KyoTokSettings selectedAvatarShapeID]);
    }
}

%end

%hook TTKCommentAvatarView

- (void)layoutSublayersOfLayer:(CALayer *)layer {
    %orig(layer);
    if (layer == self.layer) {
        [KyoTokActiveCommentAvatarViews() addObject:self];
        KyoTokApplyAvatarShapeToCommentView(self, [KyoTokSettings selectedAvatarShapeID]);
    }
}

%end

%hook AWEIMAvatarView

- (void)p_reloadLayout {
    %orig;
    if ([self respondsToSelector:@selector(imageView)]) {
        UIView *img = [self imageView];
        if ([img isKindOfClass:[UIView class]]) {
            [KyoTokActiveAvatarViews() addObject:img];
            KyoTokApplyAvatarShapeToView(img, [KyoTokSettings selectedAvatarShapeID]);
        }
    }
}

%end

%hook TTKAvatarSocialAvatarView

- (void)layoutSubviews {
    %orig;
    if ([self respondsToSelector:@selector(avatarView)]) {
        UIView *av = [self avatarView];
        if ([av isKindOfClass:[UIView class]]) {
            [KyoTokActiveAvatarViews() addObject:av];
            KyoTokApplyAvatarShapeToView(av, [KyoTokSettings selectedAvatarShapeID]);
        }
    }
}

%end

%hook AWEPlayInteractionUserAvatarView

- (void)layoutSubviews {
    %orig;
    if ([self respondsToSelector:@selector(userAvatarView)]) {
        UIView *av = [self userAvatarView];
        if ([av isKindOfClass:[UIView class]]) {
            KyoTokStyleFeedAvatarView(av);
        }
    }
}

- (void)updateLayoutWithLive:(BOOL)isLive {
    %orig(isLive);
    NSString *shapeID = [KyoTokSettings selectedAvatarShapeID];
    if ([self respondsToSelector:@selector(userAvatarView)]) {
        UIView *av = [self userAvatarView];
        if ([av isKindOfClass:[UIView class]]) {
            [KyoTokActiveAvatarViews() addObject:av];
            KyoTokApplyAvatarShapeInsideContainer(av, shapeID, 0);
            if (CGRectGetWidth(av.bounds) >= 24.0) {
                KyoTokReshapeConcentricRingsAroundAvatarView(av, shapeID);
            }
            KyoTokStyleFeedAvatarView(av);
        }
    }
}

%end

%hook TTKProfileAvatarNormalComponent

- (void)updateUI {
    %orig;
    KyoTokApplyProfileAvatarComponent(self, nil);
    __weak TTKProfileAvatarNormalComponent *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        TTKProfileAvatarNormalComponent *strongSelf = weakSelf;
        if (strongSelf) {
            KyoTokApplyProfileAvatarComponent(strongSelf, nil);
        }
    });
}

- (void)avatarDidLoad:(id)avatar {
    %orig(avatar);
    KyoTokApplyProfileAvatarComponent(self, avatar);
    __weak TTKProfileAvatarNormalComponent *weakSelf = self;
    __weak UIView *weakAvatar = [avatar isKindOfClass:[UIView class]] ? (UIView *)avatar : nil;
    dispatch_async(dispatch_get_main_queue(), ^{
        TTKProfileAvatarNormalComponent *strongSelf = weakSelf;
        if (strongSelf) {
            KyoTokApplyProfileAvatarComponent(strongSelf, weakAvatar);
        }
    });
}

%end

%hook AWEABTestManager

- (id)getStableValueWithKey:(NSString *)key {
    if ([key isKindOfClass:[NSString class]]) {
        if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) {
            if ([key isEqualToString:@"enable_liquid_glass_smaller_450"] ||
                [key isEqualToString:@"ttk_tabbar_liquid_glass_fix"]) {
                return @1;
            }
        }
        id suiteOverride = KyoTokLiquidSuiteOverrideForABKey(key);
        if (suiteOverride != nil) {
            return suiteOverride;
        }
    }
    return %orig(key);
}

%end

%hook TTKTabBarLiquidGlassConfig

+ (BOOL)liquidGlassABEnabled {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

+ (BOOL)isLiquidGlassTabBarAllowed {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) {
        static BOOL logged = NO;
        if (!logged) {
            logged = YES;
            os_log(OS_LOG_DEFAULT, "KyoTok native LiquidGlass allowed = YES (orig=%d)", %orig);
        }
        return YES;
    }
    return %orig;
}

+ (NSInteger)liquidGlassTabBarLaunchOpt {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return 1;
    return %orig;
}

+ (BOOL)foldScreenLiquidGlassEnabled {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

+ (BOOL)nonFullScreenLiquidGlassEnabled {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

+ (BOOL)buttonTextEnabled {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

+ (BOOL)verticalButtonTextAlwaysShow {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

+ (BOOL)scrollScaleEnabled {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

+ (BOOL)plusButtonIconSizeFixEnabled {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

+ (BOOL)pillFirstDeferredTabSwitchEnabled {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

+ (BOOL)hasFullBarBackgroundAllowlist {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return NO;
    return %orig;
}

+ (BOOL)isFullBarBackgroundEnabledForTabIdentifier:(id)identifier {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return NO;
    return %orig(identifier);
}

%end

%hook TTKTabBarButtonDefaultContentView

- (BOOL)usesLiquidGlassButtonLayout {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

%end

%hook TTKTransitionTabBarSnapshotHelper

+ (BOOL)usesLiquidGlassChrome {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

%end

%hook TTKIOS26LiquidGlassSwitch

+ (BOOL)isFixEnabled {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

%end

%hook TTKPhotoModeABTest

+ (BOOL)enablePhotomodeLiquidGlassAdaption {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

%end

%hook TTKVisualSearchAppearanceConfig

- (BOOL)feedTagLiquidGlassEnabled {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

- (BOOL)resultLiquidGlassEnabled {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

%end

%hook AWEFeedInteractionElementScreenAdaptor

+ (BOOL)enableLiquidGlassForSmallerThan450Devices {
    if ([KyoTokSettings boolForKey:@"tabbar_matte_blur"] ||
        [KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) {
        static BOOL logged = NO;
        if (!logged) {
            logged = YES;
            os_log(OS_LOG_DEFAULT, "KyoTok native LiquidGlass <450pt = YES (orig=%d)", %orig);
        }
        return YES;
    }
    return %orig;
}

+ (BOOL)videoContainerExtendsUnderTabBar {
    if ([KyoTokSettings boolForKey:@"tabbar_matte_blur"] ||
        [KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) {
        return YES;
    }
    return %orig;
}

%end

%hook TTKBizUIComponentDependencyImpl

- (BOOL)isTabBarIOS26LiquidGlassFixEnabled {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

- (BOOL)isLiquidGlassTabBarAllowed {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

%end

%hook TTKPhotoModeNeutralBackdropCoordinator

+ (BOOL)supportsLiquidGlass {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) return YES;
    return %orig;
}

%end

%end



void KyoTokInitVisualHooks(void) {
    %init(VisualHooks);
}
