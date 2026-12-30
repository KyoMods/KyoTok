%config(generator=internal);
#import "KyoTokHooksPrivate.h"

static const void *KyoTokNickOursFlagKey = &KyoTokNickOursFlagKey;
static const void *KyoTokNickOrigColorKey = &KyoTokNickOrigColorKey;
static const void *KyoTokNickLastSigKey = &KyoTokNickLastSigKey;
static const void *KyoTokNickLastUIDKey = &KyoTokNickLastUIDKey;
static const void *KyoTokNickLastForceMineKey = &KyoTokNickLastForceMineKey;
static const void *KyoTokProfileNickScanTimeKey = &KyoTokProfileNickScanTimeKey;

static NSInteger KyoTokNickApplyDepth = 0;

@interface KyoTokCommentUsernameView : UIView
- (void)configureWithUsername:(id)name
             showVerifiedIcon:(BOOL)tick
                      comment:(id)comment
    shouldAdaptForNowMemories:(BOOL)now
                    cellWidth:(double)width
                 isSubComment:(BOOL)sub;
- (id)exposedUserNameLabel;
@end

@interface KyoTokNickAuthorModel : NSObject
- (id)author;
@end

@interface TTKProfileExternalInfoAccountNickNameComponent : NSObject
- (BOOL)p_isFromHomePage;
@end

@interface KyoTokNickNamedView : NSObject
- (id)nameLabel;
- (id)avatarUser;
- (id)infoSwitchAccountTitleView;
- (id)nicknameTitleLabel;
- (id)user;
@end

static NSHashTable<UILabel *> *KyoTokTrackedNickLabels(void) {
    static NSHashTable<UILabel *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

static NSCache<NSString *, UIColor *> *KyoTokNickPatternCache(void) {
    static NSCache<NSString *, UIColor *> *cache;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cache = [NSCache new];
        cache.countLimit = 128;
    });
    return cache;
}

static BOOL KyoTokIsOurNickColor(UIColor *color) {
    return [color isKindOfClass:[UIColor class]] &&
           [objc_getAssociatedObject(color, KyoTokNickOursFlagKey) boolValue];
}

static UIColor *KyoTokColorFromHexRGB(uint32_t hex) {
    CGFloat r = (CGFloat)((hex >> 16) & 0xFF) / 255.0;
    CGFloat g = (CGFloat)((hex >> 8) & 0xFF) / 255.0;
    CGFloat b = (CGFloat)(hex & 0xFF) / 255.0;
    return [UIColor colorWithRed:r green:g blue:b alpha:1.0];
}

static UIColor *KyoTokGradientPatternColor(KyoTokNickGradientOption *preset,
                                           CGFloat textWidth,
                                           CGFloat startX) {
    if (!preset || preset.hexColors.count == 0) return nil;
    CGFloat span = MAX(12.0, ceil(textWidth / 4.0) * 4.0);
    CGFloat offset = MAX(0.0, round(startX / 4.0) * 4.0);
    NSString *key = [NSString stringWithFormat:@"%@|%.0f|%.0f", preset.identifier, span, offset];
    UIColor *cached = [KyoTokNickPatternCache() objectForKey:key];
    if (cached) return cached;

    CGFloat totalW = MAX(span + offset + 2.0, 16.0);
    CGFloat totalH = 2.0;

    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
    fmt.scale = 1.0;
    fmt.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(totalW, totalH) format:fmt];
    UIImage *img = [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextRef cg = ctx.CGContext;
        NSArray<NSNumber *> *hexList = preset.hexColors;
        NSMutableArray *cgColors = [NSMutableArray arrayWithCapacity:hexList.count];
        for (NSNumber *num in hexList) {
            [cgColors addObject:(__bridge id)KyoTokColorFromHexRGB((uint32_t)num.unsignedLongLongValue).CGColor];
        }
        if (cgColors.count == 1) {
            [cgColors addObject:cgColors.firstObject];
        }
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGGradientRef grad = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)cgColors, NULL);
        CGColorSpaceRelease(cs);
        if (!grad) return;
        CGContextDrawLinearGradient(cg, grad,
                                    CGPointMake(offset, 0.0),
                                    CGPointMake(offset + span, 0.0),
                                    kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);
        CGGradientRelease(grad);
    }];

    UIColor *pattern = img ? [UIColor colorWithPatternImage:img] : nil;
    if (pattern) {
        objc_setAssociatedObject(pattern, KyoTokNickOursFlagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [KyoTokNickPatternCache() setObject:pattern forKey:key];
    }
    return pattern;
}

static NSString *KyoTokLabelPlainText(UILabel *label) {
    if (!label) return nil;
    NSString *text = label.text;
    if (!text.length && label.attributedText.length) {
        text = label.attributedText.string;
    }
    return [text isKindOfClass:[NSString class]] ? text : nil;
}

static NSString *KyoTokNormalizeNickCompare(NSString *raw) {
    if (![raw isKindOfClass:[NSString class]] || !raw.length) return @"";
    NSMutableString *out = [NSMutableString stringWithCapacity:raw.length];
    [raw enumerateSubstringsInRange:NSMakeRange(0, raw.length)
                            options:NSStringEnumerationByComposedCharacterSequences
                         usingBlock:^(NSString *ch, NSRange r, NSRange er, BOOL *stop) {
        if ([ch rangeOfCharacterFromSet:NSCharacterSet.alphanumericCharacterSet].location != NSNotFound ||
            [ch rangeOfCharacterFromSet:NSCharacterSet.symbolCharacterSet].location != NSNotFound ||
            [ch rangeOfCharacterFromSet:NSCharacterSet.punctuationCharacterSet].location != NSNotFound) {
            [out appendString:ch];
        }
    }];
    return out.lowercaseString;
}

static id KyoTokCurrentLoginUser(void) {
    Class svcCls = objc_getClass("AWEUserService");
    SEL sharedSel = NSSelectorFromString(@"sharedService");
    SEL userSel = NSSelectorFromString(@"currentLoginUser");
    if (!svcCls || ![svcCls respondsToSelector:sharedSel]) return nil;
    @try {
        id svc = ((id (*)(id, SEL))[svcCls methodForSelector:sharedSel])(svcCls, sharedSel);
        if (!svc || ![svc respondsToSelector:userSel]) return nil;
        return ((id (*)(id, SEL))[svc methodForSelector:userSel])(svc, userSel);
    } @catch (__unused NSException *ex) {
        return nil;
    }
}

static NSString *KyoTokSafeStringProp(id obj, NSString *selectorName) {
    if (!obj || !selectorName.length) return nil;
    SEL sel = NSSelectorFromString(selectorName);
    if (![obj respondsToSelector:sel]) return nil;
    @try {
        id val = [obj valueForKey:selectorName];
        if ([val isKindOfClass:[NSString class]]) return (NSString *)val;
        if ([val respondsToSelector:@selector(stringValue)]) return [val stringValue];
    } @catch (__unused NSException *ex) {}
    return nil;
}

static BOOL KyoTokTextMatchesCandidate(NSString *labelText, NSString *candidate) {
    if (!labelText.length || !candidate.length) return NO;
    NSString *normLabel = KyoTokNormalizeNickCompare([labelText stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]);
    NSString *normCand = KyoTokNormalizeNickCompare(candidate);
    if (!normLabel.length || !normCand.length) return NO;
    if ([normLabel isEqualToString:normCand]) return YES;
    for (NSString *ell in @[ @"…", @"..." ]) {
        if ([normLabel hasSuffix:ell]) {
            NSString *prefix = [normLabel substringToIndex:normLabel.length - ell.length];
            if (prefix.length >= MIN((NSUInteger)3, normCand.length) && [normCand hasPrefix:prefix]) {
                return YES;
            }
        }
    }
    return NO;
}

static BOOL KyoTokMatchesCurrentUser(NSString *knownUID, NSString *labelText) {
    id me = KyoTokCurrentLoginUser();
    if (!me) return NO;
    NSString *myUID = KyoTokSafeStringProp(me, @"userID");
    if (knownUID.length > 0 && myUID.length > 0) {
        return [knownUID isEqualToString:myUID];
    }
    if (!labelText.length) return NO;
    NSString *myNick = KyoTokSafeStringProp(me, @"nickname");
    if (KyoTokTextMatchesCandidate(labelText, myNick)) return YES;
    NSString *myHandle = KyoTokSafeStringProp(me, @"uniqueID");
    if (myHandle.length > 0) {
        NSString *withAt = [myHandle hasPrefix:@"@"] ? myHandle : [@"@" stringByAppendingString:myHandle];
        if (KyoTokTextMatchesCandidate(labelText, withAt) || KyoTokTextMatchesCandidate(labelText, myHandle)) {
            return YES;
        }
    }
    return NO;
}

static BOOL KyoTokIsExcludedNickAncestor(UIView *view) {
    UIView *cur = view.superview;
    for (int up = 0; cur && up < 10; up++, cur = cur.superview) {
        if ([cur isKindOfClass:[UITextField class]] || [cur isKindOfClass:[UITextView class]]) {
            return YES;
        }
        NSString *cls = NSStringFromClass([cur class]);
        if ([cls hasPrefix:@"KyoTok"] ||
            [cls containsString:@"Mention"] ||
            [cls containsString:@"AtUser"] ||
            [cls containsString:@"AtFriend"] ||
            ([cls containsString:@"Edit"] && ![cls containsString:@"EditLabel"])) {
            return YES;
        }
    }
    return NO;
}

static void KyoTokSetLabelForegroundColorPreservingFont(UILabel *label, UIColor *color) {
    if (!label || !color) return;
    KyoTokNickApplyDepth++;
    @try {
        NSAttributedString *attr = label.attributedText;
        if ([attr isKindOfClass:[NSAttributedString class]] && attr.length > 0) {
            NSRange eff = NSMakeRange(0, 0);
            id existing = [attr attribute:NSForegroundColorAttributeName
                                  atIndex:0
                    longestEffectiveRange:&eff
                                  inRange:NSMakeRange(0, attr.length)];
            if (existing && [existing isEqual:color] && eff.length == attr.length) {
                return;
            }
            // Update only NSForegroundColorAttributeName so TUXLabel keeps its bold font and emoji stay colorful.
            NSMutableAttributedString *mut = [attr mutableCopy];
            [mut addAttribute:NSForegroundColorAttributeName value:color range:NSMakeRange(0, mut.length)];
            label.attributedText = mut;
        } else {
            if (![label.textColor isEqual:color]) {
                label.textColor = color;
            }
        }
    } @catch (__unused NSException *ex) {
    } @finally {
        KyoTokNickApplyDepth--;
    }
}

static void KyoTokRestoreNickLabelColor(UILabel *label) {
    if (!label) return;
    UIColor *orig = objc_getAssociatedObject(label, KyoTokNickOrigColorKey);
    if (KyoTokIsOurNickColor(orig)) orig = nil;
    UIColor *cur = label.textColor;
    BOOL attrHasOurs = NO;
    NSAttributedString *attr = label.attributedText;
    if ([attr isKindOfClass:[NSAttributedString class]] && attr.length > 0) {
        id fg = [attr attribute:NSForegroundColorAttributeName atIndex:0 effectiveRange:NULL];
        if (KyoTokIsOurNickColor(fg)) attrHasOurs = YES;
    }
    if (KyoTokIsOurNickColor(cur) || attrHasOurs) {
        UIColor *restore = orig ?: [UIColor labelColor];
        KyoTokSetLabelForegroundColorPreservingFont(label, restore);
    }
    objc_setAssociatedObject(label, KyoTokNickOrigColorKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(label, KyoTokNickLastSigKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

static void KyoTokMeasureNickSpan(UILabel *label, NSString *text, CGFloat *outStart, CGFloat *outWidth) {
    UIFont *font = label.font ?: [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
    NSString *trimmed = [text stringByReplacingOccurrencesOfString:@"\uFFFC" withString:@""];
    trimmed = [trimmed stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    CGFloat textW = 0.0;
    if (label.attributedText.length > 0) {
        CGSize fit = [label.attributedText boundingRectWithSize:CGSizeMake(MAX(CGRectGetWidth(label.bounds), 400.0), MAX(CGRectGetHeight(label.bounds), 120.0))
                                                       options:NSStringDrawingUsesLineFragmentOrigin
                                                       context:nil].size;
        textW = ceil(fit.width);
    }
    if (textW <= 1.0 && trimmed.length > 0) {
        textW = ceil([trimmed sizeWithAttributes:@{ NSFontAttributeName: font }].width);
    }
    CGFloat labelW = CGRectGetWidth(label.bounds);
    if (textW <= 1.0) textW = MAX(labelW, 24.0);
    if (labelW > 4.0) textW = MIN(textW, labelW);

    CGFloat startX = 0.0;
    if (labelW > textW + 2.0) {
        if (label.textAlignment == NSTextAlignmentCenter) {
            startX = (labelW - textW) * 0.5;
        } else if (label.textAlignment == NSTextAlignmentRight) {
            startX = labelW - textW;
        }
    }
    if (outStart) *outStart = MAX(0.0, startX);
    if (outWidth) *outWidth = MAX(12.0, textW);
}

static void KyoTokPaintNickLabel(UILabel *label, NSString *knownUID, BOOL forceMine) {
    if (KyoTokNickApplyDepth > 0) return;
    if (![label isKindOfClass:[UILabel class]]) return;
    if (KyoTokIsExcludedNickAncestor(label)) return;

    KyoTokWeakAdd(KyoTokTrackedNickLabels(), label);
    if (knownUID.length > 0) {
        objc_setAssociatedObject(label, KyoTokNickLastUIDKey, knownUID, OBJC_ASSOCIATION_COPY_NONATOMIC);
    } else {
        knownUID = objc_getAssociatedObject(label, KyoTokNickLastUIDKey);
    }
    if (forceMine) {
        objc_setAssociatedObject(label, KyoTokNickLastForceMineKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    } else {
        forceMine = [objc_getAssociatedObject(label, KyoTokNickLastForceMineKey) boolValue];
    }

    if (![KyoTokSettings boolForKey:@"nick_gradient"]) {
        KyoTokRestoreNickLabelColor(label);
        return;
    }

    NSString *text = KyoTokLabelPlainText(label);
    if (!text.length) return;

    NSString *scope = [KyoTokSettings nickGradientScope];
    if ([scope isEqualToString:@"mine"] && !forceMine && !KyoTokMatchesCurrentUser(knownUID, text)) {
        KyoTokRestoreNickLabelColor(label);
        return;
    }

    KyoTokNickGradientOption *preset = [KyoTokSettings activeNickGradientOption];
    CGFloat startX = 0.0, width = 0.0;
    KyoTokMeasureNickSpan(label, text, &startX, &width);
    CGFloat spanBucket = ceil(width / 4.0) * 4.0;
    CGFloat offsetBucket = round(startX / 4.0) * 4.0;
    NSString *sig = [NSString stringWithFormat:@"%@|%@|%.0f|%.0f|%@",
                     preset.identifier, scope, spanBucket, offsetBucket, text];

    NSString *lastSig = objc_getAssociatedObject(label, KyoTokNickLastSigKey);
    UIColor *currentColor = nil;
    if (label.attributedText.length > 0) {
        currentColor = [label.attributedText attribute:NSForegroundColorAttributeName atIndex:0 effectiveRange:NULL];
    } else {
        currentColor = label.textColor;
    }
    if ([lastSig isEqualToString:sig] && KyoTokIsOurNickColor(currentColor)) {
        return;
    }

    if (!objc_getAssociatedObject(label, KyoTokNickOrigColorKey)) {
        UIColor *cur = label.textColor;
        if (!KyoTokIsOurNickColor(cur) && [cur isKindOfClass:[UIColor class]]) {
            objc_setAssociatedObject(label, KyoTokNickOrigColorKey, cur, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        } else if (label.attributedText.length > 0) {
            id fg = [label.attributedText attribute:NSForegroundColorAttributeName atIndex:0 effectiveRange:NULL];
            if ([fg isKindOfClass:[UIColor class]] && !KyoTokIsOurNickColor(fg)) {
                objc_setAssociatedObject(label, KyoTokNickOrigColorKey, fg, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }
    }

    UIColor *pattern = KyoTokGradientPatternColor(preset, width, startX);
    if (!pattern) return;
    KyoTokSetLabelForegroundColorPreservingFont(label, pattern);
    objc_setAssociatedObject(label, KyoTokNickLastSigKey, sig, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

static NSString *KyoTokUIDFromModel(id model) {
    if (!model) return nil;
    NSString *uid = KyoTokSafeStringProp(model, @"userID");
    if (!uid.length) uid = KyoTokSafeStringProp(model, @"uid");
    return uid.length ? uid : nil;
}

static UILabel *KyoTokInnerNameLabel(UIView *view) {
    if ([view isKindOfClass:[UILabel class]]) return (UILabel *)view;
    if (!view) return nil;
    if ([view respondsToSelector:@selector(nameLabel)]) {
        @try {
            id n = [view valueForKey:@"nameLabel"];
            if ([n isKindOfClass:[UILabel class]]) return (UILabel *)n;
        } @catch (__unused NSException *ex) {}
    }
    return nil;
}

static id KyoTokReadIvarObj(id obj, const char *ivarName) {
    if (!obj || !ivarName) return nil;
    Ivar iv = class_getInstanceVariable(object_getClass(obj), ivarName);
    if (!iv) return nil;
    const char *enc = ivar_getTypeEncoding(iv);
    if (!enc || enc[0] != '@') return nil;
    return object_getIvar(obj, iv);
}

static void KyoTokStyleProfileHeader(UIViewController *vc, BOOL isMine) {
    if (!vc || !vc.isViewLoaded || !vc.view.window) return;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    NSNumber *last = objc_getAssociatedObject(vc, KyoTokProfileNickScanTimeKey);
    if (last && (now - last.doubleValue) < 0.16) return;
    objc_setAssociatedObject(vc, KyoTokProfileNickScanTimeKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    id user = nil;
    if ([vc respondsToSelector:@selector(user)]) {
        @try { user = [vc valueForKey:@"user"]; } @catch (__unused NSException *ex) {}
    }
    if (!user && isMine) user = KyoTokCurrentLoginUser();
    NSString *uid = KyoTokUIDFromModel(user);
    NSString *nick = KyoTokSafeStringProp(user, @"nickname");
    if (!nick.length) return;

    CGFloat maxY = UIScreen.mainScreen.bounds.size.height * 0.55;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:vc.view];
    NSUInteger head = 0;
    while (head < queue.count && head < 2200) {
        UIView *v = queue[head++];
        if (v.hidden || v.alpha < 0.01) continue;
        CGRect w = [v convertRect:v.bounds toView:nil];
        if (CGRectGetMinY(w) > maxY) continue;
        if ([v isKindOfClass:[UILabel class]]) {
            NSString *t = KyoTokLabelPlainText((UILabel *)v);
            if (KyoTokTextMatchesCandidate(t, nick)) {
                KyoTokPaintNickLabel((UILabel *)v, uid, isMine);
            }
        }
        if (v.subviews.count > 0 && queue.count < 2200) {
            [queue addObjectsFromArray:v.subviews];
        }
    }
}

static void KyoTokStyleInboxCellNameLabel(UIView *chatView) {
    if (!chatView) return;
    UILabel *bestLabel = nil;
    CGFloat bestScore = 0.0;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:chatView];
    NSUInteger head = 0;
    while (head < queue.count && head < 180) {
        UIView *v = queue[head++];
        if (v.hidden || v.alpha < 0.05) continue;
        NSString *cls = NSStringFromClass([v class]);
        if ([cls containsString:@"Streak"] || [cls containsString:@"Badge"] || [cls containsString:@"Unread"]) {
            continue;
        }
        if ([v isKindOfClass:[UILabel class]]) {
            UILabel *lbl = (UILabel *)v;
            NSString *t = KyoTokLabelPlainText(lbl);
            if (t.length == 0 || lbl.numberOfLines > 2) continue;
            CGRect r = [lbl convertRect:lbl.bounds toView:chatView];
            // Title sits in the upper half of the chat cell and uses the largest/semibold font.
            if (CGRectGetMinY(r) > CGRectGetHeight(chatView.bounds) * 0.48) continue;
            CGFloat fontPt = lbl.font.pointSize;
            UIFontDescriptorSymbolicTraits traits = lbl.font.fontDescriptor.symbolicTraits;
            CGFloat weightBonus = (traits & UIFontDescriptorTraitBold) ? 3.5 : 0.0;
            CGFloat score = fontPt + weightBonus - (CGRectGetMinY(r) * 0.08);
            if (fontPt >= 13.0 && score > bestScore) {
                bestScore = score;
                bestLabel = lbl;
            }
        } else if (v.subviews.count > 0) {
            [queue addObjectsFromArray:v.subviews];
        }
    }
    if (bestLabel) {
        KyoTokPaintNickLabel(bestLabel, nil, NO);
    }
}

void KyoTokApplyLiveNickGradients(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        for (UILabel *label in KyoTokWeakAll(KyoTokTrackedNickLabels())) {
            if (!label.window) {
                objc_setAssociatedObject(label, KyoTokNickLastSigKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
                continue;
            }
            KyoTokPaintNickLabel(label, nil, NO);
        }
    });
}

%group NickGradientHooks

%hook AWEPlayInteractionAuthorUserNameButton

- (void)layoutSubviews {
    %orig;
    if (![KyoTokSettings boolForKey:@"nick_gradient"] &&
        !objc_getAssociatedObject(KyoTokInnerNameLabel(KyoTokReadIvarObj(self, "_authorLabel")), KyoTokNickOrigColorKey)) {
        return;
    }
    @try {
        UIView *authorView = KyoTokReadIvarObj(self, "_authorLabel");
        UILabel *nameLbl = KyoTokInnerNameLabel(authorView);
        if (nameLbl) KyoTokPaintNickLabel(nameLbl, nil, NO);
    } @catch (__unused NSException *ex) {}
}

%end

%hook AWEUserNameLabel

- (void)layoutSubviews {
    %orig;
    UILabel *nameLbl = KyoTokInnerNameLabel((UIView *)self);
    if (!nameLbl) return;
    if (![KyoTokSettings boolForKey:@"nick_gradient"] &&
        !objc_getAssociatedObject(nameLbl, KyoTokNickOrigColorKey)) {
        return;
    }
    @try {
        KyoTokPaintNickLabel(nameLbl, nil, NO);
    } @catch (__unused NSException *ex) {}
}

%end

%end

%group CommentNickGradientHooks

%hook KyoTokCommentUsernameView

- (void)configureWithUsername:(id)name
             showVerifiedIcon:(BOOL)tick
                      comment:(id)comment
    shouldAdaptForNowMemories:(BOOL)now
                    cellWidth:(double)width
                 isSubComment:(BOOL)sub {
    %orig(name, tick, comment, now, width, sub);
    @try {
        id author = (comment && [comment respondsToSelector:@selector(author)]) ? [comment valueForKey:@"author"] : nil;
        NSString *uid = KyoTokUIDFromModel(author);
        UIView *exposed = [self respondsToSelector:@selector(exposedUserNameLabel)]
            ? [self valueForKey:@"exposedUserNameLabel"] : nil;
        UILabel *lbl = KyoTokInnerNameLabel(exposed);
        if (lbl) KyoTokPaintNickLabel(lbl, uid, NO);
    } @catch (__unused NSException *ex) {}
}

- (void)layoutSubviews {
    %orig;
    @try {
        UIView *exposed = [self respondsToSelector:@selector(exposedUserNameLabel)]
            ? [self valueForKey:@"exposedUserNameLabel"] : nil;
        UILabel *lbl = KyoTokInnerNameLabel(exposed);
        if (!lbl) return;
        if (![KyoTokSettings boolForKey:@"nick_gradient"] &&
            !objc_getAssociatedObject(lbl, KyoTokNickOrigColorKey)) {
            return;
        }
        id comment = KyoTokReadIvarObj(self, "boundComment");
        id author = (comment && [comment respondsToSelector:@selector(author)]) ? [comment valueForKey:@"author"] : nil;
        KyoTokPaintNickLabel(lbl, KyoTokUIDFromModel(author), NO);
    } @catch (__unused NSException *ex) {}
}

%end

%end

%group NickGradientExtraHooks

%hook AWEIMMessageTitleView

- (void)layoutSubviews {
    %orig;
    @try {
        UILabel *lbl = KyoTokReadIvarObj(self, "_titleLabel");
        if (!lbl) return;
        if (![KyoTokSettings boolForKey:@"nick_gradient"] &&
            !objc_getAssociatedObject(lbl, KyoTokNickOrigColorKey)) {
            return;
        }
        id vm = KyoTokReadIvarObj(self, "_viewModel");
        id user = (vm && [vm respondsToSelector:@selector(avatarUser)]) ? [vm valueForKey:@"avatarUser"] : nil;
        KyoTokPaintNickLabel(lbl, KyoTokUIDFromModel(user), NO);
    } @catch (__unused NSException *ex) {}
}

%end

%hook TTKProfileExternalInfoAccountNickNameComponent

- (void)p_applyNicknameDisplayText:(NSString *)text forceRelayout:(BOOL)force {
    %orig(text, force);
    @try {
        BOOL own = NO;
        SEL homeSel = NSSelectorFromString(@"p_isFromHomePage");
        if ([self respondsToSelector:homeSel]) {
            own = ((BOOL (*)(id, SEL))[self methodForSelector:homeSel])(self, homeSel);
        }
        UILabel *lbl = nil;
        if (own) {
            id switchVC = KyoTokReadIvarObj(self, "_switchAccountViewController");
            id titleView = (switchVC && [switchVC respondsToSelector:@selector(infoSwitchAccountTitleView)])
                ? [switchVC valueForKey:@"infoSwitchAccountTitleView"] : nil;
            lbl = (titleView && [titleView respondsToSelector:@selector(nicknameTitleLabel)])
                ? [titleView valueForKey:@"nicknameTitleLabel"] : nil;
        } else {
            lbl = KyoTokReadIvarObj(self, "_otherPageNameLabel");
        }
        if ([lbl isKindOfClass:[UILabel class]]) {
            KyoTokPaintNickLabel(lbl, nil, own);
        }
    } @catch (__unused NSException *ex) {}
}

%end

%hook TTKProfileHomeViewController

- (void)viewDidLayoutSubviews {
    %orig;
    if (![KyoTokSettings boolForKey:@"nick_gradient"]) return;
    @try { KyoTokStyleProfileHeader((UIViewController *)self, YES); } @catch (__unused NSException *ex) {}
}

%end

%hook TTKProfileOtherViewController

- (void)viewDidLayoutSubviews {
    %orig;
    if (![KyoTokSettings boolForKey:@"nick_gradient"]) return;
    @try { KyoTokStyleProfileHeader((UIViewController *)self, NO); } @catch (__unused NSException *ex) {}
}

%end

%hook AWEIMInboxChatCollectionViewCell

- (void)layoutSubviews {
    %orig;
    if (![KyoTokSettings boolForKey:@"nick_gradient"]) return;
    @try {
        UIView *chatView = KyoTokReadIvarObj(self, "_chatView");
        KyoTokStyleInboxCellNameLabel(chatView);
    } @catch (__unused NSException *ex) {}
}

%end

%end

void KyoTokInitNickGradientHooks(void) {
    %init(NickGradientHooks);
    %init(NickGradientExtraHooks);
    Class commentUserCls = objc_getClass("_TtC17TikTokCommentImpl22TTKCommentUsernameView");
    if (commentUserCls) {
        %init(CommentNickGradientHooks, KyoTokCommentUsernameView = commentUserCls);
    }
}
