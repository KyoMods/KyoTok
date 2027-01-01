%config(generator=internal);
#import "KyoTokLiquidSuitePrivate.h"

static const void *KyoTokDrawerFooterKey = &KyoTokDrawerFooterKey;
static const void *KyoTokDrawerNativeRowKey = &KyoTokDrawerNativeRowKey;
static const void *KyoTokDrawerOwnerVCKey = &KyoTokDrawerOwnerVCKey;
static const void *KyoTokDrawerMirrorLabelKey = &KyoTokDrawerMirrorLabelKey;
static const void *KyoTokDrawerMirrorIconKey = &KyoTokDrawerMirrorIconKey;
static const void *KyoTokDrawerMirrorLabelTagKey = &KyoTokDrawerMirrorLabelTagKey;
static const void *KyoTokDrawerSlidingBlurViewKey = &KyoTokDrawerSlidingBlurViewKey;

#pragma mark - ChatGPT-style Floating Liquid Glass Side Drawer & Extended Helpers

static BOOL KyoTokViewContainsAnyText(UIView *root, NSArray<NSString *> *needles, NSInteger maxVisits) {
    if (!root || needles.count == 0) return NO;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    NSUInteger head = 0;
    while (head < queue.count && (NSInteger)head < maxVisits) {
        UIView *cur = queue[head++];
        if ([cur isKindOfClass:[UILabel class]]) {
            NSString *txt = ((UILabel *)cur).text.lowercaseString;
            if (txt.length > 0) {
                for (NSString *n in needles) {
                    if ([txt containsString:n]) return YES;
                }
            }
        }
        [queue addObjectsFromArray:cur.subviews];
    }
    return NO;
}

static UITableView *KyoTokFindFirstTableView(UIView *root, NSInteger maxVisits) {
    if (!root) return nil;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    NSUInteger head = 0;
    while (head < queue.count && (NSInteger)head < maxVisits) {
        UIView *cur = queue[head++];
        if ([cur isKindOfClass:[UITableView class]]) return (UITableView *)cur;
        [queue addObjectsFromArray:cur.subviews];
    }
    return nil;
}

static NSIndexPath *KyoTokFindRowIndexPathMatching(UITableView *tableView, NSArray<NSString *> *needles) {
    if (!tableView || needles.count == 0) return nil;
    for (UITableViewCell *cell in tableView.visibleCells) {
        if (KyoTokViewContainsAnyText(cell, needles, 24)) {
            NSIndexPath *ip = [tableView indexPathForCell:cell];
            if (ip) return ip;
        }
    }
    return nil;
}

static UICollectionView *KyoTokFindFirstCollectionView(UIView *root, NSInteger maxVisits) {
    if (!root) return nil;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    NSUInteger head = 0;
    while (head < queue.count && (NSInteger)head < maxVisits) {
        UIView *cur = queue[head++];
        if ([cur isKindOfClass:[UICollectionView class]]) return (UICollectionView *)cur;
        [queue addObjectsFromArray:cur.subviews];
    }
    return nil;
}

static NSIndexPath *KyoTokFindCollectionIndexPathMatching(UICollectionView *cv, NSArray<NSString *> *needles) {
    if (!cv || needles.count == 0) return nil;
    for (UICollectionViewCell *cell in cv.visibleCells) {
        if (KyoTokViewContainsAnyText(cell, needles, 24)) {
            NSIndexPath *ip = [cv indexPathForCell:cell];
            if (ip) return ip;
        }
    }
    return nil;
}

static UIControl *KyoTokFindControlMatching(UIView *root, NSArray<NSString *> *needles) {
    if (!root || needles.count == 0) return nil;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    NSUInteger head = 0;
    while (head < queue.count && (NSInteger)head < 160) {
        UIView *cur = queue[head++];
        if ([cur isKindOfClass:[UILabel class]]) {
            NSString *txt = ((UILabel *)cur).text.lowercaseString;
            if (txt.length > 0) {
                for (NSString *n in needles) {
                    if ([txt containsString:n]) {
                        UIView *p = cur;
                        for (int i = 0; i < 6 && p && p != root; i++) {
                            if ([p isKindOfClass:[UIControl class]]) return (UIControl *)p;
                            p = p.superview;
                        }
                    }
                }
            }
        }
        [queue addObjectsFromArray:cur.subviews];
    }
    return nil;
}

static void KyoTokLogRowAncestorMatching(UIView *root, NSArray<NSString *> *needles, const char *tag) {
    if (!root || needles.count == 0) return;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    NSUInteger head = 0;
    while (head < queue.count && (NSInteger)head < 180) {
        UIView *cur = queue[head++];
        if ([cur isKindOfClass:[UILabel class]]) {
            NSString *txt = ((UILabel *)cur).text.lowercaseString;
            if (txt.length > 0) {
                for (NSString *n in needles) {
                    if ([txt containsString:n]) {
                        NSMutableString *chain = [NSMutableString string];
                        UIView *p = cur;
                        for (int i = 0; i < 7 && p && p != root.superview; i++) {
                            [chain appendFormat:@"%@(%luGR)->", NSStringFromClass([p class]), (unsigned long)p.gestureRecognizers.count];
                            p = p.superview;
                        }
                        os_log(OS_LOG_DEFAULT, "KyoTok drawer row %{public}s chain=%{public}@", tag, chain);
                        return;
                    }
                }
            }
        }
        [queue addObjectsFromArray:cur.subviews];
    }
}


static void KyoTokClearDrawerLayerFills(CALayer *layer, NSInteger depth) {
    if (!layer || depth < 0) return;
    if (CGRectGetWidth(layer.bounds) >= 120.0 && CGRectGetHeight(layer.bounds) >= 8.0) {
        if (layer.backgroundColor && CGColorGetAlpha(layer.backgroundColor) > 0.005) {
            layer.backgroundColor = [UIColor clearColor].CGColor;
        }
        if ([layer isKindOfClass:[CAShapeLayer class]]) {
            CAShapeLayer *sl = (CAShapeLayer *)layer;
            if (sl.fillColor && CGColorGetAlpha(sl.fillColor) > 0.005) {
                sl.fillColor = [UIColor clearColor].CGColor;
            }
        }
        if (layer.borderWidth > 0.0) layer.borderWidth = 0.0;
    }
    for (CALayer *subL in layer.sublayers) {
        KyoTokClearDrawerLayerFills(subL, depth - 1);
    }
}

@interface KyoTokDrawerPillButton : UIButton
@end

@implementation KyoTokDrawerPillButton
- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    if (UIAccessibilityIsReduceMotionEnabled()) {
        [UIView animateWithDuration:0.10 animations:^{
            self.alpha = highlighted ? 0.72 : 1.0;
        }];
        return;
    }
    [UIView animateWithDuration:0.20
                          delay:0.0
         usingSpringWithDamping:0.86
          initialSpringVelocity:0.0
                        options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{
        self.transform = highlighted ? CGAffineTransformMakeScale(0.95, 0.95) : CGAffineTransformIdentity;
        self.alpha = highlighted ? 0.88 : 1.0;
    } completion:nil];
}
@end

@interface KyoTokDrawerFooterBar : UIView
@property (nonatomic, weak) UIViewController *ownerVC;
@property (nonatomic, weak) UIView *drawerRoot;
@property (nonatomic, weak) UITableView *tableView;
@property (nonatomic, weak) UICollectionView *collectionView;
@property (nonatomic, strong) UIView *leftShadowHost;
@property (nonatomic, strong) UIVisualEffectView *leftPillGlass;
@property (nonatomic, strong) KyoTokDrawerPillButton *kyoButton;
@property (nonatomic, strong) UIView *rightShadowHost;
@property (nonatomic, strong) UIVisualEffectView *rightPillGlass;
@property (nonatomic, strong) KyoTokDrawerPillButton *qrButton;
@property (nonatomic, strong) KyoTokDrawerPillButton *settingsButton;
- (void)refreshActions;
@end

@implementation KyoTokDrawerFooterBar

- (UIView *)makeShadowHost {
    UIView *host = [[UIView alloc] initWithFrame:CGRectZero];
    host.backgroundColor = [UIColor clearColor];
    host.layer.shadowColor = [UIColor blackColor].CGColor;
    host.layer.shadowOpacity = 0.36f;
    host.layer.shadowRadius = 18.0;
    host.layer.shadowOffset = CGSizeMake(0.0, 6.0);
    return host;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.backgroundColor = [UIColor clearColor];
    objc_setAssociatedObject(self, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    UIColor *accent = KyoTokSuiteActiveAccentColor();
    UIColor *accentInk = KyoTokSuiteLuminance(accent) > 0.66
        ? [UIColor colorWithWhite:0.08 alpha:0.96]
        : [UIColor colorWithWhite:1.0 alpha:0.98];

    _leftShadowHost = [self makeShadowHost];
    [self addSubview:_leftShadowHost];

    // Native interactive Liquid Glass pill with vivid accent tint (no flat border, ChatGPT-style optical rim).
    _leftPillGlass = [[UIVisualEffectView alloc] initWithEffect:KyoTokSuiteMakeGlassEffect(NO, YES, [accent colorWithAlphaComponent:0.94])];
    _leftPillGlass.layer.cornerRadius = 27.0;
    _leftPillGlass.layer.cornerCurve = kCACornerCurveContinuous;
    _leftPillGlass.clipsToBounds = YES;
    if (!KyoTokSuiteHasNativeGlass()) {
        _leftPillGlass.backgroundColor = [accent colorWithAlphaComponent:0.92];
    }
    [_leftShadowHost addSubview:_leftPillGlass];

    _kyoButton = [KyoTokDrawerPillButton buttonWithType:UIButtonTypeCustom];
    UIImageSymbolConfiguration *symCfg =
        [UIImageSymbolConfiguration configurationWithPointSize:16.5 weight:UIImageSymbolWeightSemibold];
    UIButtonConfiguration *kyoCfg = [UIButtonConfiguration plainButtonConfiguration];
    kyoCfg.title = @"KyoTok";
    kyoCfg.image = [UIImage systemImageNamed:@"slider.horizontal.3" withConfiguration:symCfg];
    kyoCfg.imagePadding = 8.0;
    kyoCfg.baseForegroundColor = accentInk;
    kyoCfg.contentInsets = NSDirectionalEdgeInsetsMake(0.0, 20.0, 0.0, 20.0);
    kyoCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *d = [incoming mutableCopy];
        d[NSFontAttributeName] = [UIFont systemFontOfSize:16.5 weight:UIFontWeightSemibold];
        return d;
    };
    _kyoButton.configuration = kyoCfg;
    _kyoButton.accessibilityLabel = KyoTokL(@"Открыть KyoTok", @"Open KyoTok");
    [_kyoButton addTarget:self action:@selector(handleKyoTokTap) forControlEvents:UIControlEventTouchUpInside];
    [_leftPillGlass.contentView addSubview:_kyoButton];

    _rightShadowHost = [self makeShadowHost];
    [self addSubview:_rightShadowHost];

    UIColor *darkCapsuleTint = [UIColor colorWithRed:37.0/255.0 green:37.0/255.0 blue:37.0/255.0 alpha:0.62];
    _rightPillGlass = [[UIVisualEffectView alloc] initWithEffect:KyoTokSuiteMakeGlassEffect(NO, YES, darkCapsuleTint)];
    _rightPillGlass.layer.cornerRadius = 27.0;
    _rightPillGlass.layer.cornerCurve = kCACornerCurveContinuous;
    _rightPillGlass.clipsToBounds = YES;
    _rightPillGlass.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    if (!KyoTokSuiteHasNativeGlass()) {
        _rightPillGlass.backgroundColor = [UIColor colorWithRed:37.0/255.0 green:37.0/255.0 blue:37.0/255.0 alpha:0.78];
    }
    [_rightShadowHost addSubview:_rightPillGlass];

    UIImageSymbolConfiguration *iconCfg =
        [UIImageSymbolConfiguration configurationWithPointSize:19.0 weight:UIImageSymbolWeightMedium];
    _qrButton = [KyoTokDrawerPillButton buttonWithType:UIButtonTypeCustom];
    [_qrButton setImage:[UIImage systemImageNamed:@"qrcode" withConfiguration:iconCfg] forState:UIControlStateNormal];
    _qrButton.tintColor = [UIColor colorWithWhite:1.0 alpha:0.96];
    _qrButton.accessibilityLabel = @"Ваш QR-код";
    [_qrButton addTarget:self action:@selector(handleQRTap) forControlEvents:UIControlEventTouchUpInside];
    [_rightPillGlass.contentView addSubview:_qrButton];

    _settingsButton = [KyoTokDrawerPillButton buttonWithType:UIButtonTypeCustom];
    [_settingsButton setImage:[UIImage systemImageNamed:@"gearshape" withConfiguration:iconCfg] forState:UIControlStateNormal];
    _settingsButton.tintColor = [UIColor colorWithWhite:1.0 alpha:0.96];
    _settingsButton.accessibilityLabel = @"Настройки и конфиденциальность";
    [_settingsButton addTarget:self action:@selector(handleSettingsTap) forControlEvents:UIControlEventTouchUpInside];
    [_rightPillGlass.contentView addSubview:_settingsButton];

    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = CGRectGetWidth(self.bounds);
    CGFloat h = 54.0;
    CGFloat sidePad = 26.0;

    BOOL showQR = !self.qrButton.hidden;
    BOOL showGear = !self.settingsButton.hidden;
    NSInteger iconCount = (showQR ? 1 : 0) + (showGear ? 1 : 0);
    CGFloat capsuleW = (iconCount == 2) ? 122.0 : (iconCount == 1 ? 60.0 : 0.0);
    CGFloat kyoW = MIN(148.0, MAX(124.0, w - (sidePad * 2.0) - capsuleW - (iconCount > 0 ? 16.0 : 0.0)));

    // ChatGPT-proportioned full-width footer: QR | Settings dark glass capsule on the left,
    // KyoTok accent glass pill on the right, generous center gap.
    self.rightShadowHost.hidden = (iconCount == 0);
    if (iconCount > 0) {
        self.rightShadowHost.frame = CGRectMake(sidePad, 0.0, capsuleW, h);
        self.rightShadowHost.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.rightShadowHost.bounds cornerRadius:27.0].CGPath;
        self.rightPillGlass.frame = self.rightShadowHost.bounds;
        CGFloat btnW = 56.0;
        CGFloat cursor = (capsuleW - (btnW * iconCount)) * 0.5;
        if (showQR) {
            self.qrButton.frame = CGRectMake(cursor, 0.0, btnW, h);
            cursor += btnW;
        }
        if (showGear) {
            self.settingsButton.frame = CGRectMake(cursor, 0.0, btnW, h);
        }
    }

    CGFloat kyoX = (iconCount > 0) ? (w - sidePad - kyoW) : floor((w - kyoW) * 0.5);
    self.leftShadowHost.frame = CGRectMake(kyoX, 0.0, kyoW, h);
    self.leftShadowHost.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.leftShadowHost.bounds cornerRadius:27.0].CGPath;
    self.leftPillGlass.frame = self.leftShadowHost.bounds;
    self.kyoButton.frame = self.leftPillGlass.contentView.bounds;
}

- (void)refreshActions {
    NSArray<NSString *> *qrKeys = @[ @"qr-код", @"qr code", @"ваш qr" ];
    NSArray<NSString *> *gearKeys = @[ @"настройки и конфиденциальность", @"settings and privacy", @"настройки" ];
    UITableView *tv = self.tableView;
    UICollectionView *cv = self.collectionView;
    UIView *root = self.drawerRoot;
    BOOL hasQR = (tv && KyoTokFindRowIndexPathMatching(tv, qrKeys) != nil) ||
                 (cv && KyoTokFindCollectionIndexPathMatching(cv, qrKeys) != nil) ||
                 (root && KyoTokFindControlMatching(root, qrKeys) != nil);
    BOOL hasGear = (tv && KyoTokFindRowIndexPathMatching(tv, gearKeys) != nil) ||
                   (cv && KyoTokFindCollectionIndexPathMatching(cv, gearKeys) != nil) ||
                   (root && KyoTokFindControlMatching(root, gearKeys) != nil);
    BOOL hideQR = !hasQR;
    BOOL hideGear = !hasGear;
    BOOL changed = (self.qrButton.hidden != hideQR) || (self.settingsButton.hidden != hideGear);
    if (changed) {
        self.qrButton.hidden = hideQR;
        self.settingsButton.hidden = hideGear;
        [self setNeedsLayout];
    }
}

- (void)handleKyoTokTap {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [h impactOccurred];
    UIViewController *vc = self.ownerVC;
    if (vc && vc.presentingViewController) {
        [vc dismissViewControllerAnimated:YES completion:^{
            [KyoTokGlassPanel present];
        }];
    } else {
        [KyoTokGlassPanel present];
    }
}

- (void)invokeRowMatching:(NSArray<NSString *> *)needles {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    UITableView *tv = self.tableView;
    if (tv) {
        NSIndexPath *ip = KyoTokFindRowIndexPathMatching(tv, needles);
        if (ip && [tv.delegate respondsToSelector:@selector(tableView:didSelectRowAtIndexPath:)]) {
            [h impactOccurred];
            [tv.delegate tableView:tv didSelectRowAtIndexPath:ip];
            return;
        }
    }
    UICollectionView *cv = self.collectionView;
    if (cv) {
        NSIndexPath *ip = KyoTokFindCollectionIndexPathMatching(cv, needles);
        if (ip && [cv.delegate respondsToSelector:@selector(collectionView:didSelectItemAtIndexPath:)]) {
            [h impactOccurred];
            [cv.delegate collectionView:cv didSelectItemAtIndexPath:ip];
            return;
        }
    }
    UIView *root = self.drawerRoot;
    if (root) {
        UIControl *ctrl = KyoTokFindControlMatching(root, needles);
        if (ctrl) {
            [h impactOccurred];
            [ctrl sendActionsForControlEvents:UIControlEventTouchUpInside];
        }
    }
}

- (void)handleQRTap {
    [self invokeRowMatching:@[ @"qr-код", @"qr code", @"ваш qr" ]];
}

- (void)handleSettingsTap {
    [self invokeRowMatching:@[ @"настройки и конфиденциальность", @"settings and privacy", @"настройки" ]];
}

@end

static NSArray<NSString *> *KyoTokSideDrawerKeywords(void) {
    return @[
        @"кошелек", @"кошелёк", @"видео офлайн", @"tiktok studio",
        @"ваш qr-код", @"настройки и конфиденциальность", @"центр активности",
        @"wallet", @"offline videos", @"your qr code",
        @"settings and privacy", @"activity center",
    ];
}

@interface KyoTokDrawerWeakVCBox : NSObject
@property (nonatomic, weak) UIViewController *vc;
@end

@implementation KyoTokDrawerWeakVCBox
@end

static const void *KyoTokDrawerReplicantTagKey = &KyoTokDrawerReplicantTagKey;
static const void *KyoTokDrawerPinnedRectKey = &KyoTokDrawerPinnedRectKey;
static __thread BOOL KyoTokUpdatingReplicantFrame = NO;

static void KyoTokHideThinDividers(UIView *root, NSInteger depth, BOOL hide) {
    if (!root || depth < 0 || objc_getAssociatedObject(root, KyoTokSuiteIsGlassTagKey)) return;
    if (![root isKindOfClass:[UILabel class]] && ![root isKindOfClass:[UIImageView class]] &&
        ![root isKindOfClass:[UIControl class]] &&
        CGRectGetWidth(root.bounds) >= 120.0 && CGRectGetHeight(root.bounds) > 0.0 &&
        CGRectGetHeight(root.bounds) <= 14.0) {
        if (hide) {
            root.alpha = 0.0;
            root.backgroundColor = [UIColor clearColor];
            root.layer.backgroundColor = [UIColor clearColor].CGColor;
            KyoTokClearDrawerLayerFills(root.layer, 2);
        } else {
            root.alpha = 1.0;
        }
    }
    for (UIView *sub in root.subviews) {
        KyoTokHideThinDividers(sub, depth - 1, hide);
    }
}

static void KyoTokClearDrawerDimOverlay(UIView *root, NSInteger depth) {
    if (!root || depth < 0 || objc_getAssociatedObject(root, KyoTokSuiteIsGlassTagKey)) return;
    if (![root isKindOfClass:[UILabel class]] && ![root isKindOfClass:[UIImageView class]] &&
        ![root isKindOfClass:[UIVisualEffectView class]]) {
        if (root.backgroundColor && CGColorGetAlpha(root.backgroundColor.CGColor) > 0.01) {
            if (!objc_getAssociatedObject(root, KyoTokSuiteClearedFillKey)) {
                objc_setAssociatedObject(root, KyoTokSuiteClearedFillKey,
                                         root.backgroundColor, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            root.backgroundColor = [UIColor clearColor];
        }
        if (root.layer.backgroundColor && CGColorGetAlpha(root.layer.backgroundColor) > 0.01) {
            root.layer.backgroundColor = [UIColor clearColor].CGColor;
        }
    }
    for (UIView *sub in root.subviews) {
        KyoTokClearDrawerDimOverlay(sub, depth - 1);
    }
}

static void KyoTokUnpinDrawerReplicant(UIView *rep) {
    if (!rep) return;
    objc_setAssociatedObject(rep, KyoTokDrawerReplicantTagKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(rep, KyoTokDrawerPinnedRectKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void KyoTokPinDrawerReplicant(UIView *rep, CGRect targetFrame) {
    if (!rep) return;
    objc_setAssociatedObject(rep, KyoTokDrawerReplicantTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(rep, KyoTokDrawerPinnedRectKey,
                             [NSValue valueWithCGRect:targetFrame],
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [rep.layer removeAllAnimations];
    KyoTokUpdatingReplicantFrame = YES;
    rep.transform = CGAffineTransformIdentity;
    if (!CGRectEqualToRect(rep.frame, targetFrame)) {
        rep.frame = targetFrame;
    }
    KyoTokUpdatingReplicantFrame = NO;
}

static const void *KyoTokDrawerSlidingHostKey = &KyoTokDrawerSlidingHostKey;
static const void *KyoTokDrawerSlidingGradKey = &KyoTokDrawerSlidingGradKey;
static const void *KyoTokDrawerClosingKey = &KyoTokDrawerClosingKey;
static const void *KyoTokDrawerPendingRemoveKey = &KyoTokDrawerPendingRemoveKey;
static const void *KyoTokDrawerBridgeKey = &KyoTokDrawerBridgeKey;
static __thread BOOL KyoTokApplyingDrawer = NO;

static CGRect KyoTokUntransformedRectInAncestor(UIView *v, UIView *ancestor) {
    CGPoint c = v.center;
    CGSize s = v.bounds.size;
    UIView *cur = v.superview;
    while (cur && cur != ancestor) {
        c.x += cur.frame.origin.x;
        c.y += cur.frame.origin.y;
        cur = cur.superview;
    }
    return CGRectMake(c.x - s.width * 0.5, c.y - s.height * 0.5, s.width, s.height);
}

static void KyoTokResetDrawerRowView(UIView *rowRoot) {
    if (!rowRoot) return;
    [UIView performWithoutAnimation:^{
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        UILabel *mirror = objc_getAssociatedObject(rowRoot, KyoTokDrawerMirrorLabelKey);
        if (mirror) {
            mirror.hidden = YES;
            mirror.text = nil;
        }
        NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:rowRoot];
        NSUInteger head = 0;
        while (head < queue.count && head < 48) {
            UIView *cur = queue[head++];
            if (cur != rowRoot) {
                if ([objc_getAssociatedObject(cur, KyoTokDrawerMirrorLabelTagKey) boolValue]) {
                    if (cur != mirror) {
                        [cur removeFromSuperview];
                    }
                    continue;
                }
                if ([cur isKindOfClass:[UILabel class]]) {
                    if (cur.alpha < 0.99) cur.alpha = 1.0;
                } else if ([cur isKindOfClass:[UIImageView class]]) {
                    if (!CGAffineTransformIsIdentity(cur.transform)) {
                        cur.transform = CGAffineTransformIdentity;
                    }
                }
            }
            for (UIView *sub in cur.subviews) {
                [queue addObject:sub];
            }
        }
        [CATransaction commit];
    }];
}

static void KyoTokStyleDrawerRowView(UIView *rowRoot, BOOL light) {
    if (!rowRoot) return;
    CGFloat rowW = CGRectGetWidth(rowRoot.bounds);
    CGFloat rowH = CGRectGetHeight(rowRoot.bounds);
    if (rowW < 200.0 || rowH < 20.0) {
        static NSInteger skipSizeCount = 0;
        if (skipSizeCount < 6) {
            skipSizeCount++;
            os_log(OS_LOG_DEFAULT, "KyoTok rowSkip size=%gx%g cls=%{public}@", rowW, rowH, NSStringFromClass([rowRoot class]));
        }
        return;
    }

    [UIView performWithoutAnimation:^{
        [CATransaction begin];
        [CATransaction setDisableActions:YES];

        UIColor *primaryInk = light
            ? [UIColor colorWithWhite:0.08 alpha:0.96]
            : [UIColor colorWithWhite:1.0 alpha:0.96];
        UIColor *secondaryInk = light
            ? [UIColor colorWithWhite:0.0 alpha:0.58]
            : [UIColor colorWithWhite:1.0 alpha:0.62];

        // Right edge in rowRoot coords (22 pt safe inset from right screen edge).
        CGFloat rightEdge = rowW - 22.0;

        if (rowRoot.clipsToBounds) rowRoot.clipsToBounds = NO;

        // One mirror UILabel owned by rowRoot (never keyed to ephemeral inner UILabels).
        UILabel *mirror = objc_getAssociatedObject(rowRoot, KyoTokDrawerMirrorLabelKey);
        UIImageView *leftIcon = nil;
        CGRect leftIconOrigRect = CGRectZero;
        NSInteger leftIconScore = -1;
        UILabel *primaryLabel = nil;
        CGRect primaryOrigRect = CGRectZero;

        NSMutableArray<UIView *> *staleMirrors = nil;
        NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:rowRoot];
        NSUInteger head = 0;
        while (head < queue.count && head < 48) {
            UIView *cur = queue[head++];
            if (cur != rowRoot) {
                if ([objc_getAssociatedObject(cur, KyoTokDrawerMirrorLabelTagKey) boolValue]) {
                    UIImageView *curMirrorIcon = objc_getAssociatedObject(rowRoot, KyoTokDrawerMirrorIconKey);
                    if (cur != mirror && cur != curMirrorIcon) {
                        if (!staleMirrors) staleMirrors = [NSMutableArray array];
                        [staleMirrors addObject:cur];
                    }
                    continue;
                }
                if (objc_getAssociatedObject(cur, KyoTokSuiteIsGlassTagKey)) {
                    continue;
                }
                if ([cur isKindOfClass:[UIImageView class]]) {
                    UIImageView *iv = (UIImageView *)cur;
                    CGRect f = KyoTokUntransformedRectInAncestor(iv, rowRoot);
                    CGFloat iw = CGRectGetWidth(f);
                    CGFloat ih = CGRectGetHeight(f);
                    // Hide right-side chevron disclosures for a clean mirrored row.
                    if (CGRectGetMinX(f) >= rowW - 48.0 && iw > 0.0 && iw <= 28.0 && ih <= 28.0) {
                        if (!iv.hidden) {
                            iv.hidden = YES;
                        }
                        continue;
                    }
                    if (!iv.hidden && CGRectGetMinX(f) < rowW * 0.45 && iw <= 44.0 && ih <= 44.0) {
                        // On frame 1, TikTok's left icon already has img=1 and a=1.00 while its frame is {0,0}.
                        // Hide it immediately regardless of size so it can never pop in on the left.
                        if (iv.alpha > 0.01) {
                            iv.alpha = 0.0;
                        }
                        if (iv.image) {
                            // Rows can contain leading 0x0 UIImageViews with placeholder images before the real icon
                            // (e.g. "Настройки и конфиденциальность" has two {0,0} views before x=15).
                            // Prefer real-sized and non-zero-origin icons over {0,0} stubs.
                            BOOL hasRealSize = (iw >= 10.0 && ih >= 10.0);
                            BOOL hasRealOrigin = (CGRectGetMinX(f) >= 4.0);
                            NSInteger score = (hasRealSize ? 4 : 0) + (hasRealOrigin ? 2 : 0);
                            if (score >= leftIconScore) {
                                leftIconScore = score;
                                leftIcon = iv;
                                if (hasRealSize) {
                                    leftIconOrigRect = f;
                                } else {
                                    leftIconOrigRect = CGRectMake(f.origin.x, CGRectGetMidY(rowRoot.bounds) - 11.0, 22.0, 22.0);
                                }
                            }
                        }
                    }
                } else if ([cur isKindOfClass:[UILabel class]]) {
                    UILabel *lbl = (UILabel *)cur;
                    if (!lbl.hidden && lbl.text.length > 0) {
                        CGRect f = KyoTokUntransformedRectInAncestor(lbl, rowRoot);
                        if (CGRectGetWidth(f) >= 4.0) {
                            if (!primaryLabel || CGRectGetWidth(f) > CGRectGetWidth(primaryOrigRect)) {
                                primaryLabel = lbl;
                                primaryOrigRect = f;
                            }
                        }
                    }
                } else if (cur.clipsToBounds) {
                    cur.clipsToBounds = NO;
                }
            }
            for (UIView *sub in cur.subviews) {
                [queue addObject:sub];
            }
        }

        for (UIView *stale in staleMirrors) {
            [stale removeFromSuperview];
        }

        // Treat any cell taller than a section header as a menu row even before its icon
        // finishes laying out, so rows never flash left-aligned during the slide-in animation.
        BOOL isRowLabel = (leftIcon != nil) || (rowH > 44.0);
        BOOL isHeaderLabel = (!isRowLabel && rowH <= 44.0);
        if (!primaryLabel || (!isRowLabel && !isHeaderLabel)) {
            static NSInteger skipMatchCount = 0;
            if (skipMatchCount < 8) {
                skipMatchCount++;
                os_log(OS_LOG_DEFAULT, "KyoTok rowSkip match row=%gx%g lbl=%d text='%{public}@' icon=%d",
                       rowW, rowH, primaryLabel != nil, primaryLabel.text ?: @"", leftIcon != nil);
            }
            if (mirror && !mirror.hidden) {
                mirror.hidden = YES;
                mirror.text = nil;
            }
            [CATransaction commit];
            return;
        }
        {
            static NSInteger applyCount = 0;
            if (applyCount < 10) {
                applyCount++;
                os_log(OS_LOG_DEFAULT, "KyoTok rowApply '%{public}@' row=%gx%g isRow=%d win=%d outerX=%.1f",
                       primaryLabel.text ?: @"", rowW, rowH, isRowLabel,
                       rowRoot.window != nil,
                       rowRoot.window ? CGRectGetMinX([rowRoot convertRect:rowRoot.bounds toView:rowRoot.window]) : -999.0);
            }
        }

        // Keep original label transparent (not hidden) so text lookup/VoiceOver keep working
        // while the single mirror label owned by rowRoot renders at an exact uniform size.
        if (primaryLabel.alpha > 0.01) {
            primaryLabel.alpha = 0.0;
        }
        if (!mirror) {
            mirror = [[UILabel alloc] initWithFrame:CGRectZero];
            mirror.userInteractionEnabled = NO;
            mirror.numberOfLines = 1;
            mirror.adjustsFontSizeToFitWidth = YES;
            mirror.minimumScaleFactor = 0.72;
            mirror.lineBreakMode = NSLineBreakByTruncatingTail;
            mirror.textAlignment = NSTextAlignmentRight;
            objc_setAssociatedObject(mirror, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(mirror, KyoTokDrawerMirrorLabelTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(rowRoot, KyoTokDrawerMirrorLabelKey, mirror, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [rowRoot addSubview:mirror];
        }
        if (mirror.superview != rowRoot) {
            [rowRoot addSubview:mirror];
        }
        if (mirror.hidden) {
            mirror.hidden = NO;
        }

        UIFont *targetFont = isRowLabel
            ? [UIFont systemFontOfSize:18.5 weight:UIFontWeightMedium]
            : [UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium];
        UIColor *targetColor = isRowLabel ? primaryInk : secondaryInk;
        NSString *text = primaryLabel.text;
        if (![mirror.text isEqualToString:text]) {
            mirror.text = text;
        }
        if (![mirror.font isEqual:targetFont]) {
            mirror.font = targetFont;
        }
        if (![mirror.textColor isEqual:targetColor]) {
            mirror.textColor = targetColor;
        }

        CGFloat iconW = leftIcon ? CGRectGetWidth(leftIconOrigRect) : (isRowLabel ? 20.0 : 0.0);
        CGFloat iconGap = 12.0;
        // Keep BOTH mirror text and mirrorIcon strictly inside rowRoot [10, rightEdge]
        // (no +overhang!) so no ancestor clip bounds can hide the gear icon on wide rows.
        CGFloat maxAllowedW = rightEdge - 10.0 - (isRowLabel ? (iconW + iconGap) : 0.0);
        CGFloat measuredW = ceil([text sizeWithAttributes:@{ NSFontAttributeName: targetFont }].width) + 2.0;
        CGFloat textW = MIN(MAX(20.0, maxAllowedW), measuredW);
        CGFloat lineH = ceil(targetFont.lineHeight) + 2.0;
        CGFloat midY = (isRowLabel && leftIcon) ? CGRectGetMidY(leftIconOrigRect) : (isRowLabel ? CGRectGetMidY(rowRoot.bounds) : CGRectGetMidY(primaryOrigRect));
        CGFloat textMinX = rightEdge - textW;
        CGRect mirrorFrame = CGRectMake(textMinX, midY - lineH * 0.5, textW, lineH);
        if (fabs(mirror.frame.origin.x - mirrorFrame.origin.x) > 0.5 ||
            fabs(mirror.frame.origin.y - mirrorFrame.origin.y) > 0.5 ||
            fabs(mirror.frame.size.width - mirrorFrame.size.width) > 0.5 ||
            fabs(mirror.frame.size.height - mirrorFrame.size.height) > 0.5) {
            mirror.frame = mirrorFrame;
        }

        // Hide the native icon so it can never flash on the left during the slide-in
        // animation, and render a mirror UIImageView owned by rowRoot next to the mirror label.
        UIImageView *mirrorIcon = objc_getAssociatedObject(rowRoot, KyoTokDrawerMirrorIconKey);
        if (isRowLabel && leftIcon) {
            if (leftIcon.alpha > 0.01) {
                leftIcon.alpha = 0.0;
            }
            if (!CGAffineTransformIsIdentity(leftIcon.transform)) {
                leftIcon.transform = CGAffineTransformIdentity;
            }
            if (!mirrorIcon) {
                mirrorIcon = [[UIImageView alloc] initWithFrame:CGRectZero];
                mirrorIcon.userInteractionEnabled = NO;
                mirrorIcon.contentMode = UIViewContentModeScaleAspectFit;
                objc_setAssociatedObject(mirrorIcon, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                objc_setAssociatedObject(mirrorIcon, KyoTokDrawerMirrorLabelTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                objc_setAssociatedObject(rowRoot, KyoTokDrawerMirrorIconKey, mirrorIcon, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                [rowRoot addSubview:mirrorIcon];
            }
            if (mirrorIcon.superview != rowRoot) {
                [rowRoot addSubview:mirrorIcon];
            }
            if (mirrorIcon.hidden) {
                mirrorIcon.hidden = NO;
            }
            if (mirrorIcon.image != leftIcon.image) {
                mirrorIcon.image = leftIcon.image;
            }
            if (mirrorIcon.tintColor != leftIcon.tintColor) {
                mirrorIcon.tintColor = leftIcon.tintColor;
            }
            CGFloat iconH = CGRectGetHeight(leftIconOrigRect);
            CGFloat iconTargetX = MAX(10.0, textMinX - iconGap - iconW);
            CGRect mirrorIconFrame = CGRectMake(iconTargetX, midY - iconH * 0.5, iconW, iconH);
            if (fabs(mirrorIcon.frame.origin.x - mirrorIconFrame.origin.x) > 0.5 ||
                fabs(mirrorIcon.frame.origin.y - mirrorIconFrame.origin.y) > 0.5 ||
                fabs(mirrorIcon.frame.size.width - mirrorIconFrame.size.width) > 0.5 ||
                fabs(mirrorIcon.frame.size.height - mirrorIconFrame.size.height) > 0.5) {
                mirrorIcon.frame = mirrorIconFrame;
            }
        } else if (mirrorIcon && !mirrorIcon.hidden) {
            mirrorIcon.hidden = YES;
        }
        [CATransaction commit];
    }];
}

@interface KyoTokNativeDrawerRow : UIControl
@property (nonatomic, weak) UIViewController *ownerVC;
@property (nonatomic, strong) UIView *separatorLine;
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIImageView *chevronView;
- (void)applyThemeLight:(BOOL)light;
@end

@implementation KyoTokNativeDrawerRow

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.backgroundColor = [UIColor clearColor];
    self.accessibilityLabel = @"KyoTok";
    self.accessibilityTraits = UIAccessibilityTraitButton;
    objc_setAssociatedObject(self, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    _separatorLine = [[UIView alloc] initWithFrame:CGRectZero];
    _separatorLine.userInteractionEnabled = NO;
    [self addSubview:_separatorLine];

    UIImageSymbolConfiguration *iconCfg =
        [UIImageSymbolConfiguration configurationWithPointSize:18.5 weight:UIImageSymbolWeightRegular];
    _iconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"slider.horizontal.3"
                                                           withConfiguration:iconCfg]];
    _iconView.contentMode = UIViewContentModeScaleAspectFit;
    _iconView.userInteractionEnabled = NO;
    [self addSubview:_iconView];

    _titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _titleLabel.text = @"KyoTok";
    _titleLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
    _titleLabel.userInteractionEnabled = NO;
    [self addSubview:_titleLabel];

    UIImageSymbolConfiguration *chevCfg =
        [UIImageSymbolConfiguration configurationWithPointSize:12.5 weight:UIImageSymbolWeightSemibold];
    _chevronView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right"
                                                              withConfiguration:chevCfg]];
    _chevronView.contentMode = UIViewContentModeScaleAspectFit;
    _chevronView.userInteractionEnabled = NO;
    [self addSubview:_chevronView];

    [self addTarget:self action:@selector(handleTap) forControlEvents:UIControlEventTouchUpInside];
    [self applyThemeLight:NO];
    return self;
}

- (void)applyThemeLight:(BOOL)light {
    self.separatorLine.backgroundColor = light
        ? [UIColor colorWithWhite:0.0 alpha:0.09]
        : [UIColor colorWithWhite:1.0 alpha:0.10];
    self.iconView.tintColor = light
        ? [UIColor colorWithWhite:0.08 alpha:0.90]
        : [UIColor colorWithWhite:1.0 alpha:0.92];
    self.titleLabel.textColor = light
        ? [UIColor colorWithWhite:0.08 alpha:0.94]
        : [UIColor colorWithWhite:1.0 alpha:0.94];
    self.chevronView.tintColor = light
        ? [UIColor colorWithWhite:0.0 alpha:0.32]
        : [UIColor colorWithWhite:1.0 alpha:0.36];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = CGRectGetWidth(self.bounds);
    CGFloat h = CGRectGetHeight(self.bounds);
    CGFloat hairline = 1.0 / MAX(UIScreen.mainScreen.scale, 1.0);
    self.separatorLine.frame = CGRectMake(20.0, 0.0, MAX(0.0, w - 40.0), hairline);
    self.iconView.frame = CGRectMake(20.0, floor((h - 22.0) * 0.5), 22.0, 22.0);
    self.chevronView.frame = CGRectMake(w - 20.0 - 10.0, floor((h - 14.0) * 0.5), 10.0, 14.0);
    self.titleLabel.frame = CGRectMake(56.0, 0.0, MAX(0.0, w - 56.0 - 40.0), h);
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    BOOL light = (self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleLight);
    self.backgroundColor = highlighted
        ? (light ? [UIColor colorWithWhite:0.0 alpha:0.05] : [UIColor colorWithWhite:1.0 alpha:0.07])
        : [UIColor clearColor];
}

- (void)handleTap {
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [h impactOccurred];
    UIViewController *vc = self.ownerVC;
    if (vc && vc.presentingViewController) {
        [vc dismissViewControllerAnimated:YES completion:^{
            [KyoTokGlassPanel present];
        }];
    } else {
        [KyoTokGlassPanel present];
    }
}

@end

static void KyoTokRemoveNativeDrawerKyoTokRow(UIView *drawer) {
    if (!drawer) return;
    KyoTokNativeDrawerRow *row = objc_getAssociatedObject(drawer, KyoTokDrawerNativeRowKey);
    if (row) {
        [row removeFromSuperview];
        objc_setAssociatedObject(drawer, KyoTokDrawerNativeRowKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

static void KyoTokUpdateNativeDrawerKyoTokRow(UIView *drawer, UIViewController *ownerVC) {
    if (![drawer isKindOfClass:[UIView class]] || !drawer.window) return;
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"]) {
        KyoTokRemoveNativeDrawerKyoTokRow(drawer);
        return;
    }

    CGFloat w = CGRectGetWidth(drawer.bounds);
    CGFloat h = CGRectGetHeight(drawer.bounds);
    if (w < 160.0 || h < 280.0) return;

    KyoTokNativeDrawerRow *row = objc_getAssociatedObject(drawer, KyoTokDrawerNativeRowKey);
    if (!row) {
        row = [[KyoTokNativeDrawerRow alloc] initWithFrame:CGRectZero];
        objc_setAssociatedObject(drawer, KyoTokDrawerNativeRowKey, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    KyoTokDrawerWeakVCBox *vcBox = objc_getAssociatedObject(drawer, KyoTokDrawerOwnerVCKey);
    row.ownerVC = ownerVC ?: vcBox.vc;

    BOOL light = (drawer.traitCollection.userInterfaceStyle == UIUserInterfaceStyleLight);
    [row applyThemeLight:light];

    // Anchor cleanly at the bottom of the native TikTok side drawer (above safe area).
    CGFloat rowH = 52.0;
    CGFloat safeBottom = MAX(drawer.safeAreaInsets.bottom, drawer.window ? drawer.window.safeAreaInsets.bottom : 0.0);
    CGFloat rowY = h - safeBottom - 16.0 - rowH;
    CGRect targetFrame = CGRectMake(0.0, floor(rowY), w, rowH);

    if (row.superview != drawer) {
        [drawer addSubview:row];
    }
    if (!CGRectEqualToRect(row.frame, targetFrame)) {
        row.frame = targetFrame;
    }
    row.hidden = NO;
    if (drawer.subviews.lastObject != row) {
        [drawer bringSubviewToFront:row];
    }
}

void KyoTokApplyChatGPTSideDrawer(UIView *drawer, UIViewController *ownerVC) {
    if (KyoTokApplyingDrawer || ![drawer isKindOfClass:[UIView class]]) return;
    KyoTokApplyingDrawer = YES;
    @try {
    [UIView performWithoutAnimation:^{
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    @try {
    UIWindow *win = drawer.window;
    CGSize winSize = win ? win.bounds.size : drawer.bounds.size;

    // Walk up to the outermost right-anchored drawer panel so no solid parent blocks the chrome.
    UIView *outerDrawer = drawer;
    UIView *cur = drawer.superview;
    while (cur && cur != win && ![NSStringFromClass([cur class]) isEqualToString:@"UITransitionView"]) {
        if (!cur.hidden && win) {
            CGRect wf = [cur convertRect:cur.bounds toView:win];
            BOOL samePanel = (CGRectGetWidth(wf) >= winSize.width * 0.48 &&
                              CGRectGetWidth(wf) <= winSize.width * 0.96 &&
                              CGRectGetHeight(wf) >= winSize.height * 0.65 &&
                              CGRectGetMinX(wf) >= 4.0);
            if (!samePanel) break;
            outerDrawer = cur;
        }
        cur = cur.superview;
    }

    static BOOL loggedChain = NO;
    if (!loggedChain) {
        loggedChain = YES;
        NSMutableString *chain = [NSMutableString string];
        UIView *p = drawer;
        for (int i = 0; i < 6 && p && p != win; i++) {
            [chain appendFormat:@"%@(%gx%g,bg=%d)->", NSStringFromClass([p class]),
             CGRectGetWidth(p.bounds), CGRectGetHeight(p.bounds), (p.backgroundColor != nil)];
            p = p.superview;
        }
        os_log(OS_LOG_DEFAULT, "KyoTok drawer chain=%{public}@", chain);
        KyoTokLogRowAncestorMatching(outerDrawer, @[ @"настройки и конфиденциальность", @"settings and privacy" ], "settings");
        KyoTokLogRowAncestorMatching(outerDrawer, @[ @"qr-код", @"qr code" ], "qr");
    }

    BOOL enabled = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"];
    KyoTokDrawerFooterBar *footer = objc_getAssociatedObject(outerDrawer, KyoTokDrawerFooterKey);
    UIView *transitionRoot = outerDrawer.superview;

    if (!enabled) {
        if (footer) {
            [footer removeFromSuperview];
            objc_setAssociatedObject(outerDrawer, KyoTokDrawerFooterKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        UIView *slidingHost = objc_getAssociatedObject(outerDrawer, KyoTokDrawerSlidingHostKey);
        if (slidingHost) {
            [slidingHost removeFromSuperview];
            objc_setAssociatedObject(outerDrawer, KyoTokDrawerSlidingHostKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (transitionRoot) {
            for (UIView *sib in transitionRoot.subviews) {
                if ([objc_getAssociatedObject(sib, KyoTokDrawerReplicantTagKey) boolValue]) {
                    KyoTokUnpinDrawerReplicant(sib);
                }
            }
        }
        KyoTokRestoreViewStyleIfNeeded(outerDrawer);
        KyoTokClearScrollAndCellFills(outerDrawer, 10, NO);
        KyoTokHideThinDividers(outerDrawer, 8, NO);
        UICollectionView *cvOff = KyoTokFindFirstCollectionView(outerDrawer, 5);
        if (cvOff) {
            for (UIView *cell in cvOff.visibleCells) {
                UIView *target = [cell isKindOfClass:[UICollectionViewCell class]]
                    ? ((UICollectionViewCell *)cell).contentView : cell;
                KyoTokResetDrawerRowView(target);
            }
        }
        KyoTokUpdateNativeDrawerKyoTokRow(outerDrawer, ownerVC);
        return;
    }

    KyoTokRemoveNativeDrawerKyoTokRow(outerDrawer);

    CGFloat w = CGRectGetWidth(outerDrawer.bounds);
    CGFloat h = CGRectGetHeight(outerDrawer.bounds);
    if (w < 160.0 || h < 280.0) return;

    // Clear every opaque/faint ancestor fill, sublayer fill, and thin section bar inside outerDrawer.
    // Keep outerDrawer unclipped so the full-width gradient and footer extend cleanly past x=58.5
    // and slide 1:1 with the drawer content during open/close/interactive swipe.
    KyoTokClearScrollAndCellFills(outerDrawer, 10, YES);
    KyoTokHideThinDividers(outerDrawer, 10, YES);
    if (outerDrawer.opaque) outerDrawer.opaque = NO;
    outerDrawer.backgroundColor = [UIColor clearColor];
    outerDrawer.layer.backgroundColor = [UIColor clearColor].CGColor;
    if (outerDrawer.clipsToBounds) outerDrawer.clipsToBounds = NO;
    outerDrawer.layer.cornerRadius = 0.0;
    outerDrawer.layer.zPosition = 0.0;

    CGFloat overhang = MAX(52.0, winSize.width - w);
    CGFloat fullW = w + overhang;
    CGRect hostFrame = CGRectMake(-overhang, 0.0, fullW, h);

    // Keep cvEarly right-anchored (no -overhang shift) so mirrored RTL rows sit cleanly on the right.
    UICollectionView *cvEarly = KyoTokFindFirstCollectionView(outerDrawer, 8);
    if (cvEarly) {
        cvEarly.backgroundColor = [UIColor clearColor];
        if (cvEarly.opaque) cvEarly.opaque = NO;
        if (cvEarly.clipsToBounds) cvEarly.clipsToBounds = NO;
        if (cvEarly.backgroundView && !cvEarly.backgroundView.hidden) {
            cvEarly.backgroundView.hidden = YES;
        }
        if (!CGAffineTransformIsIdentity(cvEarly.transform)) {
            cvEarly.transform = CGAffineTransformIdentity;
        }
    }
    UITableView *tvEarly = KyoTokFindFirstTableView(outerDrawer, 5);
    if (tvEarly) {
        tvEarly.backgroundColor = [UIColor clearColor];
        if (tvEarly.opaque) tvEarly.opaque = NO;
        if (tvEarly.clipsToBounds) tvEarly.clipsToBounds = YES;
        if (tvEarly.backgroundView && !tvEarly.backgroundView.hidden) {
            tvEarly.backgroundView.hidden = YES;
        }
    }

    BOOL light = (outerDrawer.traitCollection.userInterfaceStyle == UIUserInterfaceStyleLight);
    UIVisualEffectView *oldDrawerGlass = objc_getAssociatedObject(outerDrawer, KyoTokSuiteGlassViewKey);
    if (oldDrawerGlass) {
        [oldDrawerGlass removeFromSuperview];
        objc_setAssociatedObject(outerDrawer, KyoTokSuiteGlassViewKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    // Clear TikTok's dim backdrop overlays (leaving gestures alive) and keep _UIReplicantView pinned at x=0
    // so the profile stays anchored cleanly behind the sliding drawer during open/close/interactive swipe.
    if (transitionRoot && transitionRoot != win) {
        CGRect fullBounds = transitionRoot.bounds;
        for (UIView *sib in transitionRoot.subviews) {
            if (sib == outerDrawer || objc_getAssociatedObject(sib, KyoTokSuiteIsGlassTagKey)) continue;
            NSString *sibCls = NSStringFromClass([sib class]);
            if ([sibCls containsString:@"Replicant"]) {
                KyoTokPinDrawerReplicant(sib, fullBounds);
                if (transitionRoot.subviews.firstObject != sib) {
                    [transitionRoot sendSubviewToBack:sib];
                }
                continue;
            }
            if (CGRectGetWidth(sib.bounds) >= winSize.width * 0.90 &&
                CGRectGetHeight(sib.bounds) >= winSize.height * 0.90) {
                KyoTokClearDrawerDimOverlay(sib, 3);
            }
        }
    }

    // Single sliding frosted-glass host inside outerDrawer spanning full screen width [-overhang, w].
    UIView *slidingHost = objc_getAssociatedObject(outerDrawer, KyoTokDrawerSlidingHostKey);
    BOOL isFirstHost = (slidingHost == nil);
    if (!slidingHost) {
        slidingHost = [[UIView alloc] initWithFrame:hostFrame];
        slidingHost.userInteractionEnabled = YES;
        slidingHost.backgroundColor = [UIColor clearColor];
        objc_setAssociatedObject(slidingHost, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(outerDrawer, KyoTokDrawerSlidingHostKey, slidingHost, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [outerDrawer insertSubview:slidingHost atIndex:0];
    }
    if (!slidingHost.userInteractionEnabled) {
        slidingHost.userInteractionEnabled = YES;
    }
    if (!CGRectEqualToRect(slidingHost.frame, hostFrame)) {
        slidingHost.frame = hostFrame;
    }
    if (slidingHost.superview != outerDrawer) {
        [outerDrawer insertSubview:slidingHost atIndex:0];
    } else if (outerDrawer.subviews.firstObject != slidingHost) {
        [outerDrawer sendSubviewToBack:slidingHost];
    }

    // Exact matte frosted glass from KyoTokApplySmokedSheetBackdrop (glass comments):
    // UIBlurEffectStyleSystemThickMaterialDark/Light MUST stay at alpha = 1.0 on iOS 26/27
    // so the live Gaussian backdrop blur actually renders! Tint gradient sits inside contentView.
    UIVisualEffectView *blurView = objc_getAssociatedObject(slidingHost, KyoTokDrawerSlidingBlurViewKey);
    CAGradientLayer *grad = objc_getAssociatedObject(slidingHost, KyoTokDrawerSlidingGradKey);
    if (UIAccessibilityIsReduceTransparencyEnabled()) {
        if (blurView) {
            blurView.hidden = YES;
        }
        if (grad) {
            grad.hidden = YES;
        }
        slidingHost.backgroundColor = light
            ? [UIColor colorWithRed:0.95 green:0.955 blue:0.97 alpha:0.96]
            : [UIColor colorWithRed:0.06 green:0.065 blue:0.08 alpha:0.96];
    } else {
        slidingHost.backgroundColor = [UIColor clearColor];
        UIBlurEffectStyle blurStyle = light
            ? UIBlurEffectStyleSystemThickMaterialLight
            : UIBlurEffectStyleSystemThickMaterialDark;
        if (!blurView) {
            blurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:blurStyle]];
            blurView.userInteractionEnabled = NO;
            blurView.clipsToBounds = YES;
            objc_setAssociatedObject(blurView, KyoTokSuiteIsGlassTagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(slidingHost, KyoTokDrawerSlidingBlurViewKey, blurView, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [slidingHost insertSubview:blurView atIndex:0];
        }
        blurView.hidden = NO;
        blurView.alpha = 1.0;
        blurView.overrideUserInterfaceStyle = light ? UIUserInterfaceStyleLight : UIUserInterfaceStyleDark;
        if (!CGRectEqualToRect(blurView.frame, slidingHost.bounds)) {
            blurView.frame = slidingHost.bounds;
        }

        if (!grad) {
            grad = [CAGradientLayer layer];
            objc_setAssociatedObject(slidingHost, KyoTokDrawerSlidingGradKey, grad, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [blurView.contentView.layer addSublayer:grad];
        } else if (grad.superlayer != blurView.contentView.layer) {
            [grad removeFromSuperlayer];
            [blurView.contentView.layer addSublayer:grad];
        }
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        grad.hidden = NO;
        grad.startPoint = CGPointMake(0.0, 0.5);
        grad.endPoint = CGPointMake(1.0, 0.5);
        if (light) {
            // Matching glass comments in light mode, fading clearer toward the left.
            grad.colors = @[
                (id)[UIColor colorWithWhite:1.0 alpha:0.0].CGColor,
                (id)[UIColor colorWithWhite:1.0 alpha:0.12].CGColor,
                (id)[UIColor colorWithWhite:1.0 alpha:0.26].CGColor,
                (id)[UIColor colorWithWhite:1.0 alpha:0.38].CGColor,
            ];
            grad.locations = @[ @0.0, @0.30, @0.65, @1.0 ];
        } else {
            // Matching glass comments (rgb(9,10,14) @ 0.36) on the right, clearing out toward the left.
            grad.colors = @[
                (id)[UIColor colorWithRed:0.035 green:0.04 blue:0.055 alpha:0.0].CGColor,
                (id)[UIColor colorWithRed:0.035 green:0.04 blue:0.055 alpha:0.10].CGColor,
                (id)[UIColor colorWithRed:0.035 green:0.04 blue:0.055 alpha:0.24].CGColor,
                (id)[UIColor colorWithRed:0.035 green:0.04 blue:0.055 alpha:0.36].CGColor,
            ];
            grad.locations = @[ @0.0, @0.30, @0.65, @1.0 ];
        }
        grad.frame = blurView.contentView.bounds;
        [CATransaction commit];
    }

    if (cvEarly) {
        if (isFirstHost) {
            [cvEarly layoutIfNeeded];
        }
        static NSInteger drawerLogCount = 0;
        if (drawerLogCount < 6) {
            drawerLogCount++;
            NSMutableString *sibs = [NSMutableString string];
            for (UIView *s in (transitionRoot ? transitionRoot.subviews : @[])) {
                [sibs appendFormat:@"%@(%gx%g@%.0f,anim=%lu) ", NSStringFromClass([s class]),
                 CGRectGetWidth(s.bounds), CGRectGetHeight(s.bounds), CGRectGetMinX(s.frame),
                 (unsigned long)s.layer.animationKeys.count];
            }
            os_log(OS_LOG_DEFAULT, "KyoTok drawerApply first=%d frame=%{public}@ winX=%.1f anim=%lu cells=%lu cvCls=%{public}@ sibs=[%{public}@]",
                   isFirstHost, NSStringFromCGRect(outerDrawer.frame),
                   win ? CGRectGetMinX([outerDrawer convertRect:outerDrawer.bounds toView:win]) : -999.0,
                   (unsigned long)outerDrawer.layer.animationKeys.count,
                   (unsigned long)cvEarly.visibleCells.count, NSStringFromClass([cvEarly class]), sibs);
        }
        NSInteger cellIdx = 0;
        for (UIView *cell in cvEarly.visibleCells) {
            if (isFirstHost) {
                [cell setNeedsLayout];
                [cell layoutIfNeeded];
            }
            UIView *rowTarget = cell;
            if ([cell isKindOfClass:[UICollectionViewCell class]]) {
                UICollectionViewCell *cvc = (UICollectionViewCell *)cell;
                if (cvc.backgroundView && !cvc.backgroundView.hidden) {
                    cvc.backgroundView.hidden = YES;
                }
                rowTarget = cvc.contentView;
            }
            KyoTokClearScrollAndCellFills(cell, 5, YES);
            KyoTokHideThinDividers(cell, 5, YES);
            KyoTokStyleDrawerRowView(rowTarget, light);
            if (drawerLogCount <= 2 && cellIdx < 6) {
                UILabel *m = objc_getAssociatedObject(rowTarget, KyoTokDrawerMirrorLabelKey);
                os_log(OS_LOG_DEFAULT, "KyoTok drawerCell[%ld] cls=%{public}@ f=%{public}@ mText='%{public}@' mFrame=%{public}@ mHid=%d",
                       (long)cellIdx, NSStringFromClass([cell class]), NSStringFromCGRect(cell.frame),
                       m.text ?: @"<nil>", NSStringFromCGRect(m.frame), m ? m.hidden : -1);
            }
            cellIdx++;
        }
    }
    UITableView *tv = tvEarly ?: KyoTokFindFirstTableView(outerDrawer, 7);
    UICollectionView *cv = cvEarly ?: KyoTokFindFirstCollectionView(outerDrawer, 7);
    CGFloat safeBottom = outerDrawer.safeAreaInsets.bottom;
    CGFloat listHeight = tv ? tv.contentSize.height : (cv ? cv.contentSize.height : 0.0);
    BOOL hasRoomForFooter = (listHeight < 1.0) || (listHeight + 92.0 + safeBottom < h);
    if (!footer) {
        footer = [[KyoTokDrawerFooterBar alloc] initWithFrame:CGRectZero];
        objc_setAssociatedObject(outerDrawer, KyoTokDrawerFooterKey, footer, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [outerDrawer addSubview:footer];
    }
    KyoTokDrawerWeakVCBox *vcBox = objc_getAssociatedObject(outerDrawer, KyoTokDrawerOwnerVCKey);
    footer.ownerVC = ownerVC ?: vcBox.vc;
    footer.drawerRoot = outerDrawer;
    footer.tableView = tv;
    footer.collectionView = cv;
    if (footer.hidden == hasRoomForFooter) {
        footer.hidden = !hasRoomForFooter;
    }
    CGRect footerFrame = CGRectMake(-overhang, h - safeBottom - 8.0 - 54.0, fullW, 54.0);
    if (!CGRectEqualToRect(footer.frame, footerFrame)) {
        footer.frame = footerFrame;
    }
    if (outerDrawer.subviews.lastObject != footer) {
        [outerDrawer bringSubviewToFront:footer];
    }
    [footer refreshActions];
    } @finally {
        [CATransaction commit];
    }
    }];
    } @finally {
        KyoTokApplyingDrawer = NO;
    }
}

UIView *KyoTokFindSideDrawerPanel(UIView *root, CGSize winSize) {
    if (!root || winSize.width < 200.0 || winSize.height < 300.0) return nil;
    BOOL hasKeywords = KyoTokViewContainsAnyText(root, KyoTokSideDrawerKeywords(), 160);
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    NSUInteger head = 0;
    UIView *bestCandidate = nil;
    while (head < queue.count && head < 110) {
        UIView *cur = queue[head++];
        if (!cur.hidden && cur.alpha > 0.05 && cur.window &&
            !objc_getAssociatedObject(cur, KyoTokSuiteIsGlassTagKey)) {
            CGRect wf = [cur convertRect:cur.bounds toView:cur.window];
            BOOL rightAnchored = (CGRectGetWidth(wf) >= winSize.width * 0.48 &&
                                  CGRectGetWidth(wf) <= winSize.width * 0.96 &&
                                  CGRectGetHeight(wf) >= winSize.height * 0.65 &&
                                  CGRectGetMaxX(wf) >= winSize.width - 20.0 &&
                                  CGRectGetMinX(wf) >= 4.0);
            if (rightAnchored) {
                UIColor *bg = cur.backgroundColor;
                if (bg && CGColorGetAlpha(bg.CGColor) > 0.45) {
                    return cur;
                }
                if (hasKeywords && KyoTokFindFirstTableView(cur, 4) != nil) {
                    return cur;
                }
                if (!bestCandidate && (hasKeywords || KyoTokFindFirstTableView(cur, 4) != nil)) {
                    bestCandidate = cur;
                }
            }
        }
        [queue addObjectsFromArray:cur.subviews];
    }
    return bestCandidate;
}

void KyoTokScanWindowForSideDrawer(UIWindow *window) {
    if (!window) return;
    BOOL glassDrawer = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"];
    CGSize winSize = window.bounds.size;
    for (UIView *topSub in [window.subviews reverseObjectEnumerator]) {
        if ([NSStringFromClass([topSub class]) containsString:@"KyoTok"]) continue;
        UIView *drawer = KyoTokFindSideDrawerPanel(topSub, winSize);
        if (drawer) {
            static NSString *lastLoggedCls = nil;
            NSString *clsName = NSStringFromClass([drawer class]);
            if (![lastLoggedCls isEqualToString:clsName]) {
                lastLoggedCls = clsName;
                os_log(OS_LOG_DEFAULT, "KyoTok drawer scan hit=%{public}@ top=%{public}@ frame=%{public}@",
                       clsName, NSStringFromClass([topSub class]),
                       NSStringFromCGRect([drawer convertRect:drawer.bounds toView:window]));
            }
            if (glassDrawer) {
                KyoTokApplyChatGPTSideDrawer(drawer, nil);
            } else {
                KyoTokUpdateNativeDrawerKyoTokRow(drawer, nil);
            }
            return;
        }
    }
    // Also log the top non-KyoTok overlay candidates when drawer keywords are on screen.
    if (KyoTokViewContainsAnyText(window, KyoTokSideDrawerKeywords(), 160)) {
        for (UIView *topSub in [window.subviews reverseObjectEnumerator]) {
            if ([NSStringFromClass([topSub class]) containsString:@"KyoTok"]) continue;
            os_log(OS_LOG_DEFAULT, "KyoTok drawer keyword-window sub=%{public}@ frame=%{public}@",
                   NSStringFromClass([topSub class]), NSStringFromCGRect(topSub.frame));
            break;
        }
    }
}

void KyoTokInspectPotentialDrawerVC(UIViewController *vc, UIWindow *window) {
    if (!vc || !vc.isViewLoaded || !window) return;
    BOOL glassDrawer = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"];
    UIView *drawer = KyoTokFindSideDrawerPanel(vc.view, window.bounds.size);
    if (!drawer && KyoTokViewContainsAnyText(vc.view, KyoTokSideDrawerKeywords(), 160)) {
        for (UIView *topSub in [window.subviews reverseObjectEnumerator]) {
            if ([NSStringFromClass([topSub class]) containsString:@"KyoTok"]) continue;
            drawer = KyoTokFindSideDrawerPanel(topSub, window.bounds.size);
            if (drawer) break;
        }
    }
    if (drawer) {
        os_log(OS_LOG_DEFAULT, "KyoTok drawer vc hit=%{public}@ panel=%{public}@",
               NSStringFromClass([vc class]), NSStringFromClass([drawer class]));
        KyoTokDrawerWeakVCBox *vcBox = [KyoTokDrawerWeakVCBox new];
        vcBox.vc = vc;
        objc_setAssociatedObject(drawer, KyoTokDrawerOwnerVCKey, vcBox, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (glassDrawer) {
            KyoTokApplyChatGPTSideDrawer(drawer, vc);
        } else {
            KyoTokUpdateNativeDrawerKyoTokRow(drawer, vc);
        }
    }
}

@interface KyoTokProfileTapScanner : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *hostView;
@end

@implementation KyoTokProfileTapScanner
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    return YES;
}
- (void)handleTap:(UITapGestureRecognizer *)gr {
    UIView *host = self.hostView;
    if (!host || !host.window) return;
    CGPoint pt = [gr locationInView:host];
    CGFloat w = CGRectGetWidth(host.bounds);
    if (pt.x >= w - 96.0 && pt.y <= 150.0) {
        os_log(OS_LOG_DEFAULT, "KyoTok profile top-right tap at (%.0f, %.0f)", pt.x, pt.y);
        UIWindow *win = host.window;
        for (NSNumber *delay in @[ @0.18, @0.42, @0.75 ]) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                KyoTokScanWindowForSideDrawer(win);
            });
        }
    }
}
@end

static const void *KyoTokProfileTapScannerKey = &KyoTokProfileTapScannerKey;

static void KyoTokAttachProfileMenuTapScanner(UIView *view) {
    if (!view || objc_getAssociatedObject(view, KyoTokProfileTapScannerKey)) return;
    KyoTokProfileTapScanner *scanner = [KyoTokProfileTapScanner new];
    scanner.hostView = view;
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:scanner action:@selector(handleTap:)];
    tap.cancelsTouchesInView = NO;
    tap.delaysTouchesBegan = NO;
    tap.delaysTouchesEnded = NO;
    tap.delegate = scanner;
    [view addGestureRecognizer:tap];
    objc_setAssociatedObject(view, KyoTokProfileTapScannerKey, scanner, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}


static void KyoTokStyleEnclosingDrawerCell(UIView *view) {
    UIView *cur = view;
    for (int i = 0; i < 4 && cur; i++) {
        if ([cur isKindOfClass:[UICollectionViewCell class]]) {
            UICollectionViewCell *cvc = (UICollectionViewCell *)cur;
            if (cvc.clipsToBounds) cvc.clipsToBounds = NO;
            BOOL light = (cvc.traitCollection.userInterfaceStyle == UIUserInterfaceStyleLight);
            KyoTokStyleDrawerRowView(cvc.contentView, light);
            return;
        }
        cur = cur.superview;
    }
}

%group SuiteProfileMenuDrawerHooks
%hook TTKProfileMenuCollectionCell
- (void)prepareForReuse {
    %orig;
    UICollectionViewCell *cell = (UICollectionViewCell *)self;
    KyoTokResetDrawerRowView(cell.contentView);
}
- (void)didMoveToWindow {
    %orig;
    if (![KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"]) return;
    UICollectionViewCell *cell = (UICollectionViewCell *)self;
    if (cell.window) {
        if (cell.clipsToBounds) cell.clipsToBounds = NO;
        BOOL light = (cell.traitCollection.userInterfaceStyle == UIUserInterfaceStyleLight);
        KyoTokStyleDrawerRowView(cell.contentView, light);
    }
}
- (void)layoutSubviews {
    %orig;
    if (![KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"]) return;
    UICollectionViewCell *cell = (UICollectionViewCell *)self;
    cell.backgroundColor = [UIColor clearColor];
    cell.layer.backgroundColor = [UIColor clearColor].CGColor;
    cell.contentView.backgroundColor = [UIColor clearColor];
    cell.contentView.layer.backgroundColor = [UIColor clearColor].CGColor;
    if (cell.backgroundView && !cell.backgroundView.hidden) {
        cell.backgroundView.hidden = YES;
    }
    KyoTokClearScrollAndCellFills(cell.contentView, 4, YES);
    KyoTokClearDrawerLayerFills(cell.layer, 3);
    KyoTokHideThinDividers(cell.contentView, 4, YES);
    // Strip IGListCollectionView supplementary thin section bars sitting next to the cell.
    if (cell.superview) {
        KyoTokHideThinDividers(cell.superview, 2, YES);
    }
    if (cell.clipsToBounds) cell.clipsToBounds = NO;
    BOOL light = (cell.traitCollection.userInterfaceStyle == UIUserInterfaceStyleLight);
    KyoTokStyleDrawerRowView(cell.contentView, light);
}
- (void)setBackgroundColor:(UIColor *)color {
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"]) {
        %orig([UIColor clearColor]);
        return;
    }
    %orig(color);
}
%end

%hook TTKProfileMenuCell
- (void)didMoveToWindow {
    %orig;
    if (![KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"]) return;
    UIView *view = (UIView *)self;
    if (view.window) {
        KyoTokStyleEnclosingDrawerCell(view);
    }
}
- (void)layoutSubviews {
    %orig;
    if (![KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"]) return;
    UIView *view = (UIView *)self;
    view.backgroundColor = [UIColor clearColor];
    view.layer.backgroundColor = [UIColor clearColor].CGColor;
    if (view.clipsToBounds) view.clipsToBounds = NO;
    KyoTokClearScrollAndCellFills(view, 3, YES);
    KyoTokClearDrawerLayerFills(view.layer, 3);
    KyoTokHideThinDividers(view, 3, YES);
    KyoTokStyleEnclosingDrawerCell(view);
}
- (void)setBackgroundColor:(UIColor *)color {
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"]) {
        %orig([UIColor clearColor]);
        return;
    }
    %orig(color);
}
%end

%hook TTKCVStack
- (void)willMoveToWindow:(UIWindow *)newWindow {
    UIView *view = (UIView *)self;
    // TikTok temporarily detaches TTKCVStack for ~12ms when starting an interactive dismiss
    // transition (causing a 1-frame blank flash before the drawer reappears). Bridge that
    // 12ms gap with a static image on KyoTokOverlayWindow and remove it in didMoveToWindow.
    if (!newWindow && view.window &&
        [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"] &&
        objc_getAssociatedObject(view, KyoTokDrawerSlidingHostKey) != nil &&
        ![objc_getAssociatedObject(view, KyoTokDrawerClosingKey) boolValue] &&
        view.frame.origin.x < 140.0 &&
        CGRectGetWidth(view.bounds) >= 180.0 &&
        CGRectGetHeight(view.bounds) >= 400.0) {
        UIWindow *win = view.window;
        UIWindow *hostWin = nil;
        if (win.windowScene) {
            for (UIWindow *cand in win.windowScene.windows) {
                if (cand != win && !cand.hidden &&
                    [NSStringFromClass([cand class]) containsString:@"KyoTok"]) {
                    hostWin = cand;
                    break;
                }
            }
        }
        if (hostWin) {
            UIView *oldBridge = objc_getAssociatedObject(view, KyoTokDrawerBridgeKey);
            [oldBridge removeFromSuperview];
            CGSize winSize = win.bounds.size;
            UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
            fmt.opaque = NO;
            fmt.scale = 1.0;
            UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:winSize format:fmt];
            UIImage *img = [renderer imageWithActions:^(__unused UIGraphicsImageRendererContext *ctx) {
                [win drawViewHierarchyInRect:win.bounds afterScreenUpdates:NO];
            }];
            UIImageView *bridge = [[UIImageView alloc] initWithFrame:[win convertRect:win.bounds toWindow:hostWin]];
            bridge.image = img;
            bridge.userInteractionEnabled = NO;
            [hostWin addSubview:bridge];
            objc_setAssociatedObject(view, KyoTokDrawerBridgeKey, bridge, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                UIView *curBridge = objc_getAssociatedObject(view, KyoTokDrawerBridgeKey);
                if (curBridge == bridge) {
                    [bridge removeFromSuperview];
                    objc_setAssociatedObject(view, KyoTokDrawerBridgeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                }
            });
        }
    }
    %orig(newWindow);
}
- (void)removeFromSuperview {
    UIView *view = (UIView *)self;
    if ([objc_getAssociatedObject(view, KyoTokDrawerClosingKey) boolValue]) {
        // Hold the live view in the window until the spring slide-out completes
        // so TikTok's immediate teardown doesn't cancel the animation on frame 1.
        objc_setAssociatedObject(view, KyoTokDrawerPendingRemoveKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    %orig;
}
- (void)setFrame:(CGRect)frame {
    UIView *view = (UIView *)self;
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"] &&
        !UIAccessibilityIsReduceMotionEnabled() &&
        objc_getAssociatedObject(view, KyoTokDrawerSlidingHostKey) != nil &&
        view.window != nil) {
        CGFloat prevX = view.frame.origin.x;
        CGFloat winW = CGRectGetWidth(view.window.bounds);
        CGFloat closedThreshold = MAX(260.0, winW - 40.0);
        if (frame.origin.x < closedThreshold && view.hidden) {
            view.hidden = NO;
        }
        // TikTok updates frame.x interactively (e.g. 58.5 -> 157 -> 280) and then jumps
        // straight to 390 on release. Trigger a live spring from whatever prevX it released from.
        if (prevX >= 10.0 && prevX < closedThreshold && frame.origin.x >= closedThreshold &&
            ![objc_getAssociatedObject(view, KyoTokDrawerClosingKey) boolValue]) {
            UIWindow *win = view.window;
            CGRect startFrameInWin = [view convertRect:view.bounds toView:win];
            CGFloat overhang = MAX(52.0, winW - CGRectGetWidth(startFrameInWin));
            CGFloat winH = CGRectGetHeight(win.bounds);
            CGFloat leftEdge = MAX(0.0, CGRectGetMinX(startFrameInWin) - overhang);
            CGFloat cropW = MAX(1.0, winW - leftEdge);

            // Capture the already-composited drawer pixels (including live Gaussian blur, gradient,
            // mirrored rows/icons, and footer capsules) into a single static UIImage BEFORE %orig(frame).
            // A plain UIImageView on KyoTokOverlayWindow has zero cross-window CAContext/blur warmup blink.
            UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
            fmt.opaque = NO;
            fmt.scale = 1.0;
            UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(cropW, winH) format:fmt];
            UIImage *drawerImg = [renderer imageWithActions:^(__unused UIGraphicsImageRendererContext *ctx) {
                [win drawViewHierarchyInRect:CGRectMake(-leftEdge, 0.0, winW, winH) afterScreenUpdates:NO];
            }];

            UIWindow *hostWin = win;
            if (win.windowScene) {
                UIWindow *kyoWin = nil;
                UIWindow *normalWin = nil;
                for (UIWindow *cand in win.windowScene.windows) {
                    if (cand == win || cand.hidden) continue;
                    NSString *cls = NSStringFromClass([cand class]);
                    if (!kyoWin && [cls containsString:@"KyoTok"]) {
                        kyoWin = cand;
                    } else if (!normalWin && cand.windowLevel == UIWindowLevelNormal) {
                        normalWin = cand;
                    }
                }
                if (kyoWin) {
                    hostWin = kyoWin;
                } else if ([NSStringFromClass([win class]) containsString:@"Mask"] && normalWin) {
                    hostWin = normalWin;
                }
            }

            CGRect cropInWin = CGRectMake(leftEdge, 0.0, cropW, winH);
            CGRect hostStartFrame = (hostWin != win)
                ? [win convertRect:cropInWin toWindow:hostWin]
                : cropInWin;

            UIImageView *closeWrap = [[UIImageView alloc] initWithFrame:hostStartFrame];
            closeWrap.image = drawerImg;
            closeWrap.userInteractionEnabled = NO;
            closeWrap.contentMode = UIViewContentModeScaleToFill;
            [hostWin addSubview:closeWrap];

            objc_setAssociatedObject(view, KyoTokDrawerClosingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            %orig(frame);
            // TTKCVStack has clipsToBounds=NO and a -58.5pt left overhang (slidingHost + QR button),
            // so even at frame.x=390 its left 58.5pt stays frozen on screen behind closeWrap.
            // Hide view immediately so only closeWrap glides smoothly off-screen.
            view.hidden = YES;

            CGFloat startCenterX = CGRectGetMidX(closeWrap.frame);
            // Overshoot slightly past the right edge with a crisp ease-out curve so the drawer
            // glides continuously off-screen without stalling in a spring's asymptotic tail.
            CGFloat travel = MAX(40.0, (winW - CGRectGetMinX(closeWrap.frame)) + 24.0);
            CGFloat endCenterX = startCenterX + travel;
            NSTimeInterval dur = MIN(0.24, MAX(0.14, (double)(travel / 1400.0)));

            CABasicAnimation *posAnim = [CABasicAnimation animationWithKeyPath:@"position.x"];
            posAnim.fromValue = @(startCenterX);
            posAnim.toValue = @(endCenterX);
            posAnim.duration = dur;
            posAnim.timingFunction = [CAMediaTimingFunction functionWithControlPoints:0.22f :1.0f :0.36f :1.0f];
            posAnim.fillMode = kCAFillModeForwards;
            posAnim.removedOnCompletion = NO;
            [closeWrap.layer addAnimation:posAnim forKey:@"KyoTokCloseWrapSlide"];

            __weak UIView *weakView = view;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(dur * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                [closeWrap removeFromSuperview];
                UIView *v = weakView;
                if (!v) return;
                BOOL pendingRemove = [objc_getAssociatedObject(v, KyoTokDrawerPendingRemoveKey) boolValue];
                objc_setAssociatedObject(v, KyoTokDrawerClosingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                objc_setAssociatedObject(v, KyoTokDrawerPendingRemoveKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                if (pendingRemove && v.hidden) {
                    [v removeFromSuperview];
                }
            });
            return;
        }
    }
    %orig(frame);
}
- (void)didMoveToWindow {
    %orig;
    UIView *view = (UIView *)self;
    BOOL glassDrawer = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"];
    if (!glassDrawer) {
        if (view.window &&
            CGRectGetWidth(view.bounds) >= 180.0 && CGRectGetHeight(view.bounds) >= 400.0 &&
            KyoTokViewContainsAnyText(view, KyoTokSideDrawerKeywords(), 140)) {
            KyoTokUpdateNativeDrawerKyoTokRow(view, nil);
        }
        return;
    }
    if (view.window) {
        UIView *bridge = objc_getAssociatedObject(view, KyoTokDrawerBridgeKey);
        if (bridge) {
            // Wait one render frame (~25ms) so TTKCVStack commits its first frame in the new
            // window before removing the bridge — otherwise removing synchronously in
            // didMoveToWindow leaves a 1-frame blank flash.
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.025 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                UIView *curBridge = objc_getAssociatedObject(view, KyoTokDrawerBridgeKey);
                if (curBridge == bridge) {
                    [bridge removeFromSuperview];
                    objc_setAssociatedObject(view, KyoTokDrawerBridgeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                }
            });
        }
    }
    if (view.window &&
        (objc_getAssociatedObject(view, KyoTokDrawerSlidingHostKey) != nil ||
         (CGRectGetWidth(view.bounds) >= 180.0 && CGRectGetHeight(view.bounds) >= 400.0 &&
          KyoTokViewContainsAnyText(view, KyoTokSideDrawerKeywords(), 140)))) {
        view.backgroundColor = [UIColor clearColor];
        view.layer.backgroundColor = [UIColor clearColor].CGColor;
        if (view.clipsToBounds) view.clipsToBounds = NO;
        KyoTokApplyChatGPTSideDrawer(view, nil);
    }
}
- (void)layoutSubviews {
    %orig;
    UIView *view = (UIView *)self;
    BOOL glassDrawer = [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"];
    if (!glassDrawer) {
        if (view.window &&
            CGRectGetWidth(view.bounds) >= 180.0 && CGRectGetHeight(view.bounds) >= 400.0 &&
            KyoTokViewContainsAnyText(view, KyoTokSideDrawerKeywords(), 140)) {
            KyoTokUpdateNativeDrawerKyoTokRow(view, nil);
        }
        return;
    }
    if (objc_getAssociatedObject(view, KyoTokDrawerSlidingHostKey) != nil ||
        (CGRectGetWidth(view.bounds) >= 180.0 && CGRectGetHeight(view.bounds) >= 400.0 &&
         KyoTokViewContainsAnyText(view, KyoTokSideDrawerKeywords(), 140))) {
        view.backgroundColor = [UIColor clearColor];
        view.layer.backgroundColor = [UIColor clearColor].CGColor;
        if (view.clipsToBounds) view.clipsToBounds = NO;
        KyoTokApplyChatGPTSideDrawer(view, nil);
    }
}
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *view = (UIView *)self;
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"]) {
        UIView *slidingHost = objc_getAssociatedObject(view, KyoTokDrawerSlidingHostKey);
        if (slidingHost != nil) {
            KyoTokDrawerFooterBar *footer = objc_getAssociatedObject(view, KyoTokDrawerFooterKey);
            if (footer && !footer.hidden && footer.alpha > 0.01) {
                CGPoint fp = [footer convertPoint:point fromView:view];
                if ([footer pointInside:fp withEvent:event]) {
                    return YES;
                }
            }
            // Swallow touches inside the drawer's full-width backdrop so taps/scrolls
            // never pass through to the profile or video feed behind the open drawer.
            if (!view.hidden && view.alpha > 0.05) {
                CGPoint hp = [slidingHost convertPoint:point fromView:view];
                if (CGRectContainsPoint(slidingHost.bounds, hp)) {
                    return YES;
                }
            }
        }
    }
    return %orig(point, event);
}
- (void)setClipsToBounds:(BOOL)clipsToBounds {
    UIView *view = (UIView *)self;
    if (clipsToBounds &&
        [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"] &&
        objc_getAssociatedObject(view, KyoTokDrawerSlidingHostKey) != nil) {
        %orig(NO);
        return;
    }
    %orig(clipsToBounds);
}
- (void)setBackgroundColor:(UIColor *)color {
    UIView *view = (UIView *)self;
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"] &&
        CGRectGetWidth(view.bounds) >= 180.0 && CGRectGetHeight(view.bounds) >= 400.0 &&
        KyoTokViewContainsAnyText(view, KyoTokSideDrawerKeywords(), 140)) {
        %orig([UIColor clearColor]);
        return;
    }
    %orig(color);
}
%end
%end

%group SuiteDrawerReplicantHooks
%hook _UIReplicantView
- (void)didMoveToSuperview {
    %orig;
    if (![KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"]) return;
    UIView *rep = (UIView *)self;
    UIView *sup = rep.superview;
    if (!sup) return;
    // During interactive dismiss, TikTok inserts _UIReplicantView (the opaque profile snapshot)
    // ABOVE TTKCVStack in transitionRoot.subviews, hiding the drawer while the user drags slowly.
    // Always keep _UIReplicantView behind the sliding drawer.
    for (UIView *sib in sup.subviews) {
        if (sib != rep && objc_getAssociatedObject(sib, KyoTokDrawerSlidingHostKey) != nil) {
            KyoTokPinDrawerReplicant(rep, sup.bounds);
            if (sup.subviews.firstObject != rep) {
                [sup sendSubviewToBack:rep];
            }
            break;
        }
    }
}
- (void)setFrame:(CGRect)frame {
    if (!KyoTokUpdatingReplicantFrame &&
        [objc_getAssociatedObject(self, KyoTokDrawerReplicantTagKey) boolValue] &&
        [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"]) {
        NSValue *pinned = objc_getAssociatedObject(self, KyoTokDrawerPinnedRectKey);
        if (pinned) {
            %orig(pinned.CGRectValue);
            return;
        }
    }
    %orig(frame);
}
- (void)setCenter:(CGPoint)center {
    if (!KyoTokUpdatingReplicantFrame &&
        [objc_getAssociatedObject(self, KyoTokDrawerReplicantTagKey) boolValue] &&
        [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"]) {
        NSValue *pinned = objc_getAssociatedObject(self, KyoTokDrawerPinnedRectKey);
        if (pinned) {
            CGRect r = pinned.CGRectValue;
            %orig(CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r)));
            return;
        }
    }
    %orig(center);
}
- (void)setTransform:(CGAffineTransform)transform {
    if (!KyoTokUpdatingReplicantFrame &&
        [objc_getAssociatedObject(self, KyoTokDrawerReplicantTagKey) boolValue] &&
        [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_side_drawer"]) {
        %orig(CGAffineTransformIdentity);
        return;
    }
    %orig(transform);
}
- (void)didMoveToWindow {
    %orig;
    if (!((UIView *)self).window) {
        KyoTokUnpinDrawerReplicant((UIView *)self);
    }
}
%end
%end

%group SuiteSideDrawerProfileHooks
%hook TTKProfileHomeViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    UIViewController *vc = (UIViewController *)self;
    if (vc.isViewLoaded) {
        KyoTokAttachProfileMenuTapScanner(vc.view);
    }
}

- (void)presentViewController:(UIViewController *)vcToPresent
                     animated:(BOOL)flag
                   completion:(void (^)(void))completion {
    if (vcToPresent) {
        os_log(OS_LOG_DEFAULT, "KyoTok drawer candidate vc=%{public}@",
               NSStringFromClass([vcToPresent class]));
    }
    __weak UIViewController *weakSelf = (UIViewController *)self;
    __weak UIViewController *weakPresented = vcToPresent;
    void (^wrapped)(void) = ^{
        if (completion) completion();
        UIViewController *s = weakSelf;
        UIViewController *p = weakPresented;
        if (s && p) {
            UIWindow *win = s.view.window ?: p.view.window;
            KyoTokInspectPotentialDrawerVC(p, win);
            KyoTokScanWindowForSideDrawer(win);
        }
    };
    %orig(vcToPresent, flag, wrapped);
    for (NSNumber *delay in @[ @0.08, @0.24, @0.55 ]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            UIViewController *s = weakSelf;
            UIViewController *p = weakPresented;
            UIWindow *win = s.view.window ?: p.view.window;
            if (p && win) KyoTokInspectPotentialDrawerVC(p, win);
            if (win) KyoTokScanWindowForSideDrawer(win);
        });
    }
}

- (void)addChildViewController:(UIViewController *)childController {
    %orig(childController);
    if (!childController) return;
    __weak UIViewController *weakSelf = (UIViewController *)self;
    __weak UIViewController *weakChild = childController;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.18 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        UIViewController *s = weakSelf;
        UIViewController *c = weakChild;
        if (s && c && c.isViewLoaded && s.view.window) {
            KyoTokInspectPotentialDrawerVC(c, s.view.window);
            KyoTokScanWindowForSideDrawer(s.view.window);
        }
    });
}
%end
%end


void KyoTokInitSideDrawerHooks(void) {
    if (objc_getClass("TTKProfileHomeViewController")) {
        %init(SuiteSideDrawerProfileHooks);
    }
    Class cvStackCls = objc_getClass("TTKCVStack");
    Class menuCellCls = objc_getClass("TTKProfileMenuCell");
    Class menuColCellCls = objc_getClass("TTKProfileMenuCollectionCell");
    Class replicantCls = objc_getClass("_UIReplicantView");
    os_log(OS_LOG_DEFAULT, "KyoTok drawer classes: stack=%d cell=%d colCell=%d rep=%d",
           cvStackCls != Nil, menuCellCls != Nil, menuColCellCls != Nil, replicantCls != Nil);
    if (cvStackCls && menuCellCls && menuColCellCls) {
        %init(SuiteProfileMenuDrawerHooks,
              TTKCVStack = cvStackCls,
              TTKProfileMenuCell = menuCellCls,
              TTKProfileMenuCollectionCell = menuColCellCls);
    }
    if (replicantCls) {
        %init(SuiteDrawerReplicantHooks, _UIReplicantView = replicantCls);
    }
}
