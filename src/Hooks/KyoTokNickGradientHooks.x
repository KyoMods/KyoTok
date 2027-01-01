%config(generator=internal);
#import "KyoTokHooksPrivate.h"

static const void *KyoTokNickOursFlagKey = &KyoTokNickOursFlagKey;
static const void *KyoTokNickManagedLabelKey = &KyoTokNickManagedLabelKey;
static const char KyoTokNickOriginalRunsKey;
static const void *KyoTokNickOrigColorKey = &KyoTokNickOrigColorKey;
static const void *KyoTokNickLastSigKey = &KyoTokNickLastSigKey;
static const void *KyoTokNickLastUIDKey = &KyoTokNickLastUIDKey;
static const void *KyoTokNickLastForceMineKey = &KyoTokNickLastForceMineKey;
static const void *KyoTokProfileNickScanTimeKey = &KyoTokProfileNickScanTimeKey;

static __thread NSInteger KyoTokNickApplyDepth = 0;

@interface KyoTokCommentUsernameView : UIView
- (void)configureWithUsername:(id)name
             showVerifiedIcon:(BOOL)tick
                      comment:(id)comment
    shouldAdaptForNowMemories:(BOOL)now
                    cellWidth:(double)width
                 isSubComment:(BOOL)sub;
- (void)configureWithUsername:(id)name showVerifiedIcon:(BOOL)tick;
- (void)refreshTokenDrivenAppearance;
- (void)prepareForReuse;
- (id)exposedUserNameLabel;
@end

@interface KyoTokNickAuthorModel : NSObject
- (id)author;
@end

@interface TTKProfileExternalInfoAccountNickNameComponent : NSObject
- (BOOL)p_isFromHomePage;
- (void)updateUI;
- (void)p_applyNicknameDisplayText:(NSString *)text forceRelayout:(BOOL)force;
- (void)p_applyOtherPageNicknameWithText:(NSString *)text font:(UIFont *)font twoLines:(BOOL)twoLines;
@end

@interface TTKProfileExternalInfoUserNameComponent : NSObject
- (void)updateUI;
- (void)p_applyUsernameTitle:(NSString *)title;
- (id)userNameLabel;
- (id)common;
@end

@interface TTKProfileNickNameComponent : NSObject
- (void)updateUI;
- (BOOL)p_isFromHomePage;
@end

@interface AWESwitchAccountNavigationBarTitleView : UIView
- (void)setTitle:(NSString *)title;
- (UILabel *)titleLabel;
@end

@interface AWESwitchAccountProfileInfoTitleView : AWESwitchAccountNavigationBarTitleView
- (UILabel *)nicknameTitleLabel;
- (void)p_applyTitleLabelStyle;
- (void)applyNicknameLayoutWithText:(NSString *)text
                               font:(UIFont *)font
                           twoLines:(BOOL)twoLines
                     availableWidth:(double)width;
@end

@interface AWEPlayInteractionAuthorElement : NSObject
- (id)authorButton;
- (id)viewModel;
- (void)updateWithModel:(id)model;
- (void)updateAuthorLabel;
- (void)containerPrepareForReuse;
@end

@interface AWEIMMessageTitleView : UIView
- (void)configWithViewModel:(id)viewModel;
- (void)p_configTitleLabel;
- (void)p_configSubtitleLabel;
- (UILabel *)titleLabel;
- (UILabel *)subtitleLabel;
- (id)viewModel;
@end

@interface AWEIMInboxChatCollectionViewCell : UICollectionViewCell
- (void)prepareForReuse;
- (id)chat;
@end

@interface AWEIMChatListStateCellContentView : UIView
- (void)configureWith:(id)model configuration:(id)config;
- (void)inboxCellPrepareForReuse;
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

static NSTimer *KyoTokNickShimmerTimer;
static NSUInteger KyoTokNickShimmerFrame;
static const NSUInteger KyoTokNickShimmerFrames = 16;

static UIColor *KyoTokGradientPatternColor(KyoTokNickGradientOption *preset,
                                           CGFloat textWidth,
                                           CGFloat startX,
                                           NSUInteger shimmerFrame) {
    if (!preset || preset.hexColors.count == 0) return nil;
    CGFloat span = MAX(12.0, ceil(textWidth / 4.0) * 4.0);
    CGFloat offset = MAX(0.0, round(startX / 4.0) * 4.0);
    NSString *key = [NSString stringWithFormat:@"%@|%.0f|%.0f|%lu", preset.hexColors, span, offset, (unsigned long)shimmerFrame];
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
        if (grad) {
            CGContextDrawLinearGradient(cg, grad, CGPointMake(offset, 0), CGPointMake(offset + span, 0),
                                        kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);
            CGGradientRelease(grad);
        }
        if (shimmerFrame) {
            CGFloat progress = (CGFloat)(shimmerFrame - 1) / (KyoTokNickShimmerFrames - 1);
            CGFloat halfWidth = span * 0.28;
            CGFloat center = offset - halfWidth + progress * (span + 2 * halfWidth);
            CGFloat components[] = { 1, 1, 1, 0, 1, 1, 1, 0.28, 1, 1, 1, 0 };
            CGGradientRef sheen = CGGradientCreateWithColorComponents(cs, components, NULL, 3);
            if (sheen) {
                CGContextClipToRect(cg, CGRectMake(offset, 0, span, totalH));
                CGContextDrawLinearGradient(cg, sheen, CGPointMake(center - halfWidth, 0),
                                            CGPointMake(center + halfWidth, 0), 0);
                CGGradientRelease(sheen);
            }
        }
        CGColorSpaceRelease(cs);
    }];

    UIColor *pattern = img ? [UIColor colorWithPatternImage:img] : nil;
    if (pattern) {
        objc_setAssociatedObject(pattern, KyoTokNickOursFlagKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [KyoTokNickPatternCache() setObject:pattern forKey:key];
    }
    return pattern;
}

static NSString *KyoTokStripInvisibleAndAttachments(NSString *raw) {
    if (![raw isKindOfClass:[NSString class]] || !raw.length) return @"";
    NSMutableString *clean = [raw mutableCopy];
    // Strip NSTextAttachment replacement characters (\uFFFC) and invisible bidi/zero-width marks.
    static NSCharacterSet *stripSet;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSMutableCharacterSet *set = [NSMutableCharacterSet characterSetWithCharactersInString:
                                      @"\uFFFC\uFFFD\u200B\u200C\u200D\u200E\u200F\u2060\uFE0E\uFE0F\uFEFF"];
        stripSet = [set copy];
    });
    NSRange r = [clean rangeOfCharacterFromSet:stripSet];
    while (r.location != NSNotFound) {
        [clean deleteCharactersInRange:r];
        r = [clean rangeOfCharacterFromSet:stripSet];
    }
    return [clean stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}

static NSString *KyoTokLabelPlainText(UILabel *label) {
    if (!label) return nil;
    NSString *text = nil;
    if (label.attributedText.length > 0) {
        text = label.attributedText.string;
    }
    if (!text.length) {
        text = label.text;
    }
    if (![text isKindOfClass:[NSString class]] || !text.length) return nil;
    NSString *clean = KyoTokStripInvisibleAndAttachments(text);
    return clean.length ? clean : nil;
}

static NSString *KyoTokNormalizeNickCompare(NSString *raw) {
    NSString *clean = KyoTokStripInvisibleAndAttachments(raw);
    if (!clean.length) return @"";
    NSMutableString *out = [NSMutableString stringWithCapacity:clean.length];
    [clean enumerateSubstringsInRange:NSMakeRange(0, clean.length)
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

static NSString *KyoTokUIDFromModel(id model) {
    if (!model) return nil;
    NSString *uid = KyoTokSafeStringProp(model, @"userID");
    if (!uid.length) uid = KyoTokSafeStringProp(model, @"uid");
    if (!uid.length) uid = KyoTokSafeStringProp(model, @"secUid");
    return uid.length ? uid : nil;
}

static BOOL KyoTokTextMatchesCandidate(NSString *labelText, NSString *candidate) {
    if (!labelText.length || !candidate.length) return NO;
    NSString *normLabel = KyoTokNormalizeNickCompare(labelText);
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

static BOOL KyoTokTextMatchesHandle(NSString *labelText, NSString *uniqueID) {
    if (!labelText.length || !uniqueID.length) return NO;
    NSString *bare = [uniqueID hasPrefix:@"@"] ? [uniqueID substringFromIndex:1] : uniqueID;
    if (!bare.length) return NO;
    NSString *withAt = [@"@" stringByAppendingString:bare];
    if (KyoTokTextMatchesCandidate(labelText, withAt) || KyoTokTextMatchesCandidate(labelText, bare)) {
        return YES;
    }
    // Also match "tiktok.com/@handle" or trailing decorations like "@handle · ...".
    NSString *clean = KyoTokStripInvisibleAndAttachments(labelText).lowercaseString;
    NSString *lowAt = withAt.lowercaseString;
    if ([clean hasPrefix:lowAt]) {
        if (clean.length == lowAt.length) return YES;
        unichar next = [clean characterAtIndex:lowAt.length];
        if (![[NSCharacterSet alphanumericCharacterSet] characterIsMember:next] && next != '_' && next != '.') {
            return YES;
        }
    }
    return NO;
}

static BOOL KyoTokMatchesCurrentUser(NSString *knownUID, NSString *labelText) {
    id me = KyoTokCurrentLoginUser();
    if (!me) return NO;
    NSString *myUID = KyoTokSafeStringProp(me, @"userID");
    if (!myUID.length) myUID = KyoTokSafeStringProp(me, @"uid");
    if (knownUID.length > 0 && myUID.length > 0) {
        return [knownUID isEqualToString:myUID];
    }
    if (!labelText.length) return NO;
    NSString *myNick = KyoTokSafeStringProp(me, @"nickname");
    if (KyoTokTextMatchesCandidate(labelText, myNick)) return YES;
    NSString *myHandle = KyoTokSafeStringProp(me, @"uniqueID");
    if (KyoTokTextMatchesHandle(labelText, myHandle)) return YES;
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

static id KyoTokReadIvarObj(id obj, const char *ivarName) {
    if (!obj || !ivarName) return nil;
    Class cls = object_getClass(obj);
    Ivar iv = NULL;
    while (cls && !iv) {
        iv = class_getInstanceVariable(cls, ivarName);
        cls = class_getSuperclass(cls);
    }
    if (!iv) return nil;
    const char *enc = ivar_getTypeEncoding(iv);
    // Swift ObjC-bridged classes emit empty "" ivar type encodings.
    if (enc && enc[0] != '@' && enc[0] != '\0') return nil;
    return object_getIvar(obj, iv);
}

static UIColor *KyoTokFirstTextForegroundColor(NSAttributedString *attr) {
    if (![attr isKindOfClass:[NSAttributedString class]] || attr.length == 0) return nil;
    __block UIColor *found = nil;
    [attr enumerateAttributesInRange:NSMakeRange(0, attr.length)
                             options:0
                          usingBlock:^(NSDictionary<NSAttributedStringKey, id> *attrs, NSRange range, BOOL *stop) {
        if (attrs[NSAttachmentAttributeName]) return;
        NSString *sub = [attr.string substringWithRange:range];
        if (!KyoTokStripInvisibleAndAttachments(sub).length) return;
        id fg = attrs[NSForegroundColorAttributeName];
        if ([fg isKindOfClass:[UIColor class]]) {
            found = (UIColor *)fg;
        }
        *stop = YES;
    }];
    return found;
}

static BOOL KyoTokAttributedTextHasColorOnAllTextRuns(NSAttributedString *attr, UIColor *color) {
    if (![attr isKindOfClass:[NSAttributedString class]] || attr.length == 0 || !color) return NO;
    __block BOOL sawText = NO;
    __block BOOL allMatch = YES;
    [attr enumerateAttributesInRange:NSMakeRange(0, attr.length)
                             options:0
                          usingBlock:^(NSDictionary<NSAttributedStringKey, id> *attrs, NSRange range, BOOL *stop) {
        if (attrs[NSAttachmentAttributeName]) return;
        NSString *sub = [attr.string substringWithRange:range];
        if (!KyoTokStripInvisibleAndAttachments(sub).length) return;
        sawText = YES;
        id fg = attrs[NSForegroundColorAttributeName];
        if (!fg || ![fg isEqual:color]) {
            allMatch = NO;
            *stop = YES;
        }
    }];
    return sawText && allMatch;
}

static void KyoTokSetLabelForegroundColorPreservingFont(UILabel *label, UIColor *color) {
    if (!label || !color) return;
    KyoTokNickApplyDepth++;
    @try {
        NSAttributedString *attr = label.attributedText;
        if ([attr isKindOfClass:[NSAttributedString class]] && attr.length > 0) {
            if (!KyoTokAttributedTextHasColorOnAllTextRuns(attr, color)) {
                // Apply color only to non-attachment runs so verified badges, QR icons,
                // edit icons, TUXLabel bold fonts, and color emoji stay intact.
                if (!KyoTokIsOurNickColor(KyoTokFirstTextForegroundColor(attr))) {
                    objc_setAssociatedObject(label, &KyoTokNickOriginalRunsKey, attr, OBJC_ASSOCIATION_COPY_NONATOMIC);
                }
                NSMutableAttributedString *mut = [attr mutableCopy];
                [attr enumerateAttribute:NSAttachmentAttributeName
                                 inRange:NSMakeRange(0, attr.length)
                                 options:0
                              usingBlock:^(id attachment, NSRange range, BOOL *stop) {
                    if (!attachment && KyoTokStripInvisibleAndAttachments([attr.string substringWithRange:range]).length) {
                        [mut addAttribute:NSForegroundColorAttributeName value:color range:range];
                    }
                }];
                label.attributedText = mut;
            }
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
    UIColor *attrFg = KyoTokFirstTextForegroundColor(label.attributedText);
    if (KyoTokIsOurNickColor(cur) || KyoTokIsOurNickColor(attrFg)) {
        NSAttributedString *originalRuns = objc_getAssociatedObject(label, &KyoTokNickOriginalRunsKey);
        if (originalRuns && [originalRuns.string isEqualToString:label.attributedText.string]) {
            KyoTokNickApplyDepth++;
            @try {
                label.attributedText = originalRuns;
            } @finally {
                KyoTokNickApplyDepth--;
            }
        } else {
            KyoTokSetLabelForegroundColorPreservingFont(label, orig ?: UIColor.labelColor);
        }
    }
    objc_setAssociatedObject(label, &KyoTokNickOriginalRunsKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
    objc_setAssociatedObject(label, KyoTokNickOrigColorKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(label, KyoTokNickLastSigKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

static void KyoTokResetNickLabelForReuse(UILabel *label) {
    if (![label isKindOfClass:[UILabel class]]) return;
    objc_setAssociatedObject(label, KyoTokNickLastUIDKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
    objc_setAssociatedObject(label, KyoTokNickLastForceMineKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(label, KyoTokNickLastSigKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
    KyoTokRestoreNickLabelColor(label);
}

static void KyoTokMeasureNickSpan(UILabel *label, NSString *text, CGFloat *outStart, CGFloat *outWidth) {
    UIFont *font = label.font ?: [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
    NSString *trimmed = KyoTokStripInvisibleAndAttachments(text);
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

static void KyoTokBindAndPaintNickLabel(UILabel *label,
                                        BOOL hasExplicitOwner,
                                        NSString *knownUID,
                                        BOOL forceMine) {
    if (!NSThread.isMainThread || KyoTokNickApplyDepth > 0) return;
    if (![label isKindOfClass:[UILabel class]]) return;
    if (KyoTokIsExcludedNickAncestor(label)) return;

    objc_setAssociatedObject(label, KyoTokNickManagedLabelKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    KyoTokWeakAdd(KyoTokTrackedNickLabels(), label);

    if (hasExplicitOwner) {
        objc_setAssociatedObject(label, KyoTokNickLastUIDKey,
                                 knownUID.length ? knownUID : nil,
                                 OBJC_ASSOCIATION_COPY_NONATOMIC);
        objc_setAssociatedObject(label, KyoTokNickLastForceMineKey,
                                 forceMine ? @YES : nil,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    } else {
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
    }

    if (![KyoTokSettings boolForKey:@"nick_gradient"]) {
        KyoTokRestoreNickLabelColor(label);
        return;
    }

    NSString *text = KyoTokLabelPlainText(label);
    if (!KyoTokStripInvisibleAndAttachments(text).length) {
        KyoTokRestoreNickLabelColor(label);
        return;
    }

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
    NSUInteger frame = label.window ? KyoTokNickShimmerFrame : 0;
    NSString *sig = [NSString stringWithFormat:@"%@|%@|%.0f|%.0f|%lu|%@",
                     preset.hexColors, scope, spanBucket, offsetBucket, (unsigned long)frame, text];

    NSString *lastSig = objc_getAssociatedObject(label, KyoTokNickLastSigKey);
    UIColor *currentColor = (label.attributedText.length > 0)
        ? KyoTokFirstTextForegroundColor(label.attributedText)
        : label.textColor;
    if ([lastSig isEqualToString:sig] && KyoTokIsOurNickColor(currentColor)) {
        return;
    }

    if (!objc_getAssociatedObject(label, KyoTokNickOrigColorKey)) {
        UIColor *orig = nil;
        if (label.attributedText.length > 0) {
            UIColor *fg = KyoTokFirstTextForegroundColor(label.attributedText);
            if ([fg isKindOfClass:[UIColor class]] && !KyoTokIsOurNickColor(fg)) {
                orig = fg;
            }
        }
        if (!orig && [label.textColor isKindOfClass:[UIColor class]] && !KyoTokIsOurNickColor(label.textColor)) {
            orig = label.textColor;
        }
        if (orig) {
            objc_setAssociatedObject(label, KyoTokNickOrigColorKey, orig, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }

    UIColor *pattern = KyoTokGradientPatternColor(preset, width, startX, frame);
    if (!pattern) return;
    KyoTokSetLabelForegroundColorPreservingFont(label, pattern);
    objc_setAssociatedObject(label, KyoTokNickLastSigKey, sig, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

static void KyoTokPaintNickLabel(UILabel *label, NSString *knownUID, BOOL forceMine) {
    KyoTokBindAndPaintNickLabel(label, NO, knownUID, forceMine);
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
    id ivarLbl = KyoTokReadIvarObj(view, "_nameLabel") ?: KyoTokReadIvarObj(view, "nameLabel");
    if ([ivarLbl isKindOfClass:[UILabel class]]) return (UILabel *)ivarLbl;
    return nil;
}

static id KyoTokUserFromProfileCommon(id common) {
    if (!common) return nil;
    for (NSString *key in @[ @"user", @"userModel", @"currentUser" ]) {
        SEL sel = NSSelectorFromString(key);
        if ([common respondsToSelector:sel]) {
            @try {
                id u = [common valueForKey:key];
                if (u) return u;
            } @catch (__unused NSException *ex) {}
        }
    }
    return nil;
}

static BOOL KyoTokIsProfileComponentFromHome(id component) {
    if (!component) return NO;
    SEL homeSel = NSSelectorFromString(@"p_isFromHomePage");
    if ([component respondsToSelector:homeSel]) {
        @try {
            return ((BOOL (*)(id, SEL))[component methodForSelector:homeSel])(component, homeSel);
        } @catch (__unused NSException *ex) {}
    }
    id common = nil;
    if ([component respondsToSelector:@selector(common)]) {
        @try { common = [component valueForKey:@"common"]; } @catch (__unused NSException *ex) {}
    }
    if (!common) common = KyoTokReadIvarObj(component, "_common");
    for (NSString *flag in @[ @"isCurrentUser", @"isFromHomePage", @"fromHomePage" ]) {
        SEL sel = NSSelectorFromString(flag);
        if (common && [common respondsToSelector:sel]) {
            @try {
                if ([[common valueForKey:flag] boolValue]) return YES;
            } @catch (__unused NSException *ex) {}
        }
    }
    return NO;
}

static void KyoTokStyleProfileHeader(UIViewController *vc, BOOL isMine) {
    if (!vc || !vc.isViewLoaded || !vc.view.window) return;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    NSNumber *last = objc_getAssociatedObject(vc, KyoTokProfileNickScanTimeKey);
    if (last && (now - last.doubleValue) < 0.14) return;
    objc_setAssociatedObject(vc, KyoTokProfileNickScanTimeKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    id user = nil;
    if ([vc respondsToSelector:@selector(user)]) {
        @try { user = [vc valueForKey:@"user"]; } @catch (__unused NSException *ex) {}
    }
    if (!user && isMine) user = KyoTokCurrentLoginUser();
    NSString *uid = KyoTokUIDFromModel(user);
    NSString *nick = KyoTokSafeStringProp(user, @"nickname");
    NSString *uniqueID = KyoTokSafeStringProp(user, @"uniqueID");
    if (!nick.length && !uniqueID.length) return;

    CGFloat maxY = UIScreen.mainScreen.bounds.size.height * 0.58;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:vc.view];
    NSUInteger head = 0;
    while (head < queue.count && head < 2400) {
        UIView *v = queue[head++];
        if (v.hidden) continue;
        if (![v isKindOfClass:[UILabel class]] && v.alpha < 0.01) continue;
        CGRect w = [v convertRect:v.bounds toView:nil];
        if (CGRectGetMinY(w) > maxY) continue;
        if ([v isKindOfClass:[UILabel class]]) {
            UILabel *lbl = (UILabel *)v;
            NSString *t = KyoTokLabelPlainText(lbl);
            if (t.length > 0 &&
                ((nick.length && KyoTokTextMatchesCandidate(t, nick)) ||
                 (uniqueID.length && KyoTokTextMatchesHandle(t, uniqueID)))) {
                KyoTokBindAndPaintNickLabel(lbl, YES, uid, isMine);
            }
        }
        if (v.subviews.count > 0 && queue.count < 2400) {
            [queue addObjectsFromArray:v.subviews];
        }
    }
}

static NSString *KyoTokPeerUIDFromChatModel(id chat) {
    if (!chat) return nil;
    for (NSString *key in @[ @"uid", @"peerUserID", @"peerUid", @"otherUserID", @"userID" ]) {
        NSString *val = KyoTokSafeStringProp(chat, key);
        if (val.length) return val;
    }
    for (NSString *userKey in @[ @"user", @"peerUser", @"otherUser", @"contactUser" ]) {
        SEL sel = NSSelectorFromString(userKey);
        if ([chat respondsToSelector:sel]) {
            @try {
                id u = [chat valueForKey:userKey];
                NSString *uid = KyoTokUIDFromModel(u);
                if (uid.length) return uid;
            } @catch (__unused NSException *ex) {}
        }
    }
    return nil;
}

static UILabel *KyoTokFindInboxCellNameLabel(UIView *rootView) {
    if (!rootView) return nil;
    Class chatListTitleCls = objc_getClass("_TtC17TikTokIMImplSwift17ChatListTitleView");
    UILabel *bestLabel = nil;
    CGFloat bestScore = 0.0;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:rootView];
    NSUInteger head = 0;
    while (head < queue.count && head < 220) {
        UIView *v = queue[head++];
        if (v.hidden || v.alpha < 0.05) continue;
        if (chatListTitleCls && [v isKindOfClass:chatListTitleCls]) {
            id directLbl = KyoTokReadIvarObj(v, "nameLabel");
            if ([directLbl isKindOfClass:[UILabel class]]) {
                return (UILabel *)directLbl;
            }
        }
        NSString *cls = NSStringFromClass([v class]);
        if ([cls containsString:@"Streak"] || [cls containsString:@"Badge"] || [cls containsString:@"Unread"]) {
            continue;
        }
        if ([v isKindOfClass:[UILabel class]]) {
            UILabel *lbl = (UILabel *)v;
            NSString *t = KyoTokLabelPlainText(lbl);
            if (t.length == 0 || lbl.numberOfLines > 2) continue;
            CGRect r = [lbl convertRect:lbl.bounds toView:rootView];
            if (CGRectGetHeight(rootView.bounds) > 8.0 &&
                CGRectGetMinY(r) > CGRectGetHeight(rootView.bounds) * 0.48) {
                continue;
            }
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
    return bestLabel;
}

static void KyoTokPaintProfileNickComponent(id comp) {
    @try {
        BOOL own = KyoTokIsProfileComponentFromHome(comp);
        id common = nil;
        SEL commonSel = NSSelectorFromString(@"p_getCommonModel");
        if ([comp respondsToSelector:commonSel]) {
            common = ((id (*)(id, SEL))[comp methodForSelector:commonSel])(comp, commonSel);
        }
        id user = KyoTokUserFromProfileCommon(common);
        if (!user && own) user = KyoTokCurrentLoginUser();
        NSString *uid = KyoTokUIDFromModel(user);
        if (!own && uid.length > 0) {
            NSString *myUID = KyoTokUIDFromModel(KyoTokCurrentLoginUser());
            if (myUID.length > 0 && [uid isEqualToString:myUID]) own = YES;
        }
        UILabel *lbl = nil;
        if (own) {
            id switchVC = KyoTokReadIvarObj(comp, "_switchAccountViewController");
            id titleView = (switchVC && [switchVC respondsToSelector:@selector(infoSwitchAccountTitleView)])
                ? [switchVC valueForKey:@"infoSwitchAccountTitleView"] : nil;
            lbl = (titleView && [titleView respondsToSelector:@selector(nicknameTitleLabel)])
                ? [titleView valueForKey:@"nicknameTitleLabel"] : nil;
            if (!lbl && [titleView respondsToSelector:@selector(titleLabel)]) {
                lbl = [titleView valueForKey:@"titleLabel"];
            }
        } else {
            lbl = KyoTokReadIvarObj(comp, "_otherPageNameLabel");
        }
        if ([lbl isKindOfClass:[UILabel class]]) {
            KyoTokBindAndPaintNickLabel(lbl, YES, uid, own);
        }
    } @catch (__unused NSException *ex) {}
}

static void KyoTokPaintProfileUserNameComponent(id comp) {
    @try {
        BOOL own = KyoTokIsProfileComponentFromHome(comp);
        id common = KyoTokReadIvarObj(comp, "_common");
        if (!common && [comp respondsToSelector:@selector(common)]) {
            common = [comp valueForKey:@"common"];
        }
        id user = KyoTokUserFromProfileCommon(common);
        if (!user && own) user = KyoTokCurrentLoginUser();
        NSString *uid = KyoTokUIDFromModel(user);
        if (!own && uid.length > 0) {
            NSString *myUID = KyoTokUIDFromModel(KyoTokCurrentLoginUser());
            if (myUID.length > 0 && [uid isEqualToString:myUID]) own = YES;
        }
        UIView *userNameView = KyoTokReadIvarObj(comp, "_userNameLabel");
        if (!userNameView && [comp respondsToSelector:@selector(userNameLabel)]) {
            userNameView = [comp valueForKey:@"userNameLabel"];
        }
        UILabel *lbl = KyoTokInnerNameLabel(userNameView);
        if (lbl) {
            KyoTokBindAndPaintNickLabel(lbl, YES, uid, own);
        }
    } @catch (__unused NSException *ex) {}
}

static void KyoTokPaintMessageTitleView(AWEIMMessageTitleView *titleView) {
    @try {
        id vm = KyoTokReadIvarObj(titleView, "_viewModel");
        if (!vm && [titleView respondsToSelector:@selector(viewModel)]) {
            vm = [titleView viewModel];
        }
        id user = (vm && [vm respondsToSelector:@selector(avatarUser)]) ? [vm valueForKey:@"avatarUser"] : nil;
        NSString *uid = KyoTokUIDFromModel(user);
        NSString *handle = KyoTokSafeStringProp(user, @"uniqueID");

        UILabel *lbl = KyoTokReadIvarObj(titleView, "_titleLabel");
        if (!lbl && [titleView respondsToSelector:@selector(titleLabel)]) {
            lbl = [titleView titleLabel];
        }
        if ([lbl isKindOfClass:[UILabel class]]) {
            KyoTokBindAndPaintNickLabel(lbl, YES, uid, NO);
        }

        // Subtitle in DM header may show @username or activity status ("Active now").
        // Only paint it when it is actually a @username handle.
        UILabel *subLbl = KyoTokReadIvarObj(titleView, "_subtitleLabel");
        if (!subLbl && [titleView respondsToSelector:@selector(subtitleLabel)]) {
            subLbl = [titleView subtitleLabel];
        }
        if ([subLbl isKindOfClass:[UILabel class]]) {
            NSString *subText = KyoTokLabelPlainText(subLbl);
            BOOL isHandle = (subText.length > 1 && [subText hasPrefix:@"@"]) ||
                            (handle.length > 0 && KyoTokTextMatchesHandle(subText, handle));
            if (isHandle) {
                KyoTokBindAndPaintNickLabel(subLbl, YES, uid, NO);
            } else if (objc_getAssociatedObject(subLbl, KyoTokNickManagedLabelKey)) {
                KyoTokResetNickLabelForReuse(subLbl);
                objc_setAssociatedObject(subLbl, KyoTokNickManagedLabelKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }
    } @catch (__unused NSException *ex) {}
}

static void KyoTokPaintFeedAuthorElement(AWEPlayInteractionAuthorElement *elem) {
    @try {
        UIView *btn = KyoTokReadIvarObj(elem, "_authorButton");
        if (!btn && [elem respondsToSelector:@selector(authorButton)]) {
            btn = [elem authorButton];
        }
        UIView *authorLabelView = btn ? KyoTokReadIvarObj(btn, "_authorLabel") : nil;
        UILabel *nameLbl = KyoTokInnerNameLabel(authorLabelView);
        if (!nameLbl) return;

        id vm = KyoTokReadIvarObj(elem, "_viewModel");
        if (!vm && [elem respondsToSelector:@selector(viewModel)]) {
            vm = [elem viewModel];
        }
        id aweme = (vm && [vm respondsToSelector:@selector(model)]) ? [vm valueForKey:@"model"] : nil;
        id author = (aweme && [aweme respondsToSelector:@selector(author)]) ? [aweme valueForKey:@"author"] : nil;
        NSString *uid = KyoTokUIDFromModel(author);
        BOOL isMine = NO;
        SEL curAuthorSel = NSSelectorFromString(@"currentUserIsAuthor");
        if (vm && [vm respondsToSelector:curAuthorSel]) {
            isMine = ((BOOL (*)(id, SEL))[vm methodForSelector:curAuthorSel])(vm, curAuthorSel);
        }
        KyoTokBindAndPaintNickLabel(nameLbl, YES, uid, isMine);
    } @catch (__unused NSException *ex) {}
}

static void KyoTokRepaintNickLabels(BOOL visibleOnly) {
    for (UILabel *label in KyoTokWeakAll(KyoTokTrackedNickLabels())) {
        UIWindow *window = label.window;
        if (!window) {
            if (!visibleOnly) {
                objc_setAssociatedObject(label, KyoTokNickLastSigKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
            }
            continue;
        }
        if (visibleOnly) {
            if (!objc_getAssociatedObject(label, KyoTokNickLastSigKey) ||
                !CGRectIntersectsRect(window.bounds, [label convertRect:label.bounds toView:window])) continue;
            UIView *ancestor = label;
            while (ancestor && !ancestor.hidden && ancestor.alpha > 0.01) ancestor = ancestor.superview;
            if (ancestor) continue;
        }
        KyoTokPaintNickLabel(label, nil, NO);
    }
}

static void KyoTokUpdateNickShimmerTimer(void) {
    BOOL enabled = [KyoTokSettings boolForKey:@"nick_gradient"] && [KyoTokSettings boolForKey:@"nick_gradient_shimmer"] &&
        !UIAccessibilityIsReduceMotionEnabled() && UIApplication.sharedApplication.applicationState == UIApplicationStateActive;
    if (!enabled) {
        [KyoTokNickShimmerTimer invalidate];
        KyoTokNickShimmerTimer = nil;
        KyoTokNickShimmerFrame = 0;
    } else if (!KyoTokNickShimmerTimer) {
        CFTimeInterval start = CACurrentMediaTime();
        KyoTokNickShimmerTimer = [NSTimer timerWithTimeInterval:0.09 repeats:YES block:^(__unused NSTimer *timer) {
            CFTimeInterval position = fmod(CACurrentMediaTime() - start, 5.0);
            NSUInteger frame = position < 1.44 ? MIN(KyoTokNickShimmerFrames, 1 + (NSUInteger)(position / 0.09)) : 0;
            if (KyoTokNickShimmerFrame == frame) return;
            KyoTokNickShimmerFrame = frame;
            KyoTokRepaintNickLabels(YES);
        }];
        KyoTokNickShimmerTimer.tolerance = 0.01;
        [NSRunLoop.mainRunLoop addTimer:KyoTokNickShimmerTimer forMode:NSDefaultRunLoopMode];
    }
}

void KyoTokApplyLiveNickGradients(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        KyoTokUpdateNickShimmerTimer();
        KyoTokRepaintNickLabels(NO);
    });
}

%group NickGradientHooks

%hook UILabel

- (void)setText:(NSString *)text {
    %orig(text);
    if (KyoTokNickApplyDepth > 0) return;
    if (!objc_getAssociatedObject(self, KyoTokNickManagedLabelKey)) return;
    if ([KyoTokSettings boolForKey:@"nick_gradient"]) {
        KyoTokPaintNickLabel((UILabel *)self, nil, NO);
    }
}

- (void)setAttributedText:(NSAttributedString *)attributedText {
    %orig(attributedText);
    if (KyoTokNickApplyDepth > 0) return;
    if (!objc_getAssociatedObject(self, KyoTokNickManagedLabelKey)) return;
    if ([KyoTokSettings boolForKey:@"nick_gradient"]) {
        KyoTokPaintNickLabel((UILabel *)self, nil, NO);
    }
}

- (void)setTextColor:(UIColor *)textColor {
    if (KyoTokNickApplyDepth > 0) {
        %orig(textColor);
        return;
    }
    if (!objc_getAssociatedObject(self, KyoTokNickManagedLabelKey)) {
        %orig(textColor);
        return;
    }
    if ([textColor isKindOfClass:[UIColor class]] && !KyoTokIsOurNickColor(textColor)) {
        objc_setAssociatedObject(self, KyoTokNickOrigColorKey, textColor, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    %orig(textColor);
    if ([KyoTokSettings boolForKey:@"nick_gradient"]) {
        KyoTokPaintNickLabel((UILabel *)self, nil, NO);
    }
}

%end

%hook TUXLabel

- (void)layoutSubviews {
    %orig;
    if (KyoTokNickApplyDepth > 0) return;
    if (!objc_getAssociatedObject(self, KyoTokNickManagedLabelKey)) return;
    if ([KyoTokSettings boolForKey:@"nick_gradient"] ||
        objc_getAssociatedObject(self, KyoTokNickOrigColorKey)) {
        KyoTokPaintNickLabel((UILabel *)self, nil, NO);
    }
}

%end

%hook AWEPlayInteractionAuthorUserNameButton

- (void)layoutSubviews {
    %orig;
    UIView *authorView = KyoTokReadIvarObj(self, "_authorLabel");
    UILabel *nameLbl = KyoTokInnerNameLabel(authorView);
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

%hook AWEPlayInteractionAuthorElement

- (void)updateWithModel:(id)model {
    %orig(model);
    KyoTokPaintFeedAuthorElement((AWEPlayInteractionAuthorElement *)self);
}

- (void)updateAuthorLabel {
    %orig;
    KyoTokPaintFeedAuthorElement((AWEPlayInteractionAuthorElement *)self);
}

- (void)containerPrepareForReuse {
    %orig;
    @try {
        UIView *btn = KyoTokReadIvarObj(self, "_authorButton");
        UIView *authorView = btn ? KyoTokReadIvarObj(btn, "_authorLabel") : nil;
        UILabel *nameLbl = KyoTokInnerNameLabel(authorView);
        if (nameLbl) KyoTokResetNickLabelForReuse(nameLbl);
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

- (void)setTextColor:(UIColor *)color {
    %orig(color);
    if (KyoTokNickApplyDepth > 0) return;
    UILabel *nameLbl = KyoTokInnerNameLabel((UIView *)self);
    if (!nameLbl) return;
    if ([color isKindOfClass:[UIColor class]] && !KyoTokIsOurNickColor(color)) {
        objc_setAssociatedObject(nameLbl, KyoTokNickOrigColorKey, color, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if ([KyoTokSettings boolForKey:@"nick_gradient"]) {
        @try { KyoTokPaintNickLabel(nameLbl, nil, NO); } @catch (__unused NSException *ex) {}
    }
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
        if (lbl) KyoTokBindAndPaintNickLabel(lbl, YES, uid, NO);

        UIView *replyView = KyoTokReadIvarObj(self, "replyUserLabel");
        UILabel *replyLbl = KyoTokInnerNameLabel(replyView);
        if (replyLbl && !replyView.hidden) {
            KyoTokBindAndPaintNickLabel(replyLbl, YES, nil, NO);
        }
    } @catch (__unused NSException *ex) {}
}

- (void)configureWithUsername:(id)name showVerifiedIcon:(BOOL)tick {
    %orig(name, tick);
    @try {
        id comment = KyoTokReadIvarObj(self, "boundComment");
        id author = (comment && [comment respondsToSelector:@selector(author)]) ? [comment valueForKey:@"author"] : nil;
        UIView *exposed = [self respondsToSelector:@selector(exposedUserNameLabel)]
            ? [self valueForKey:@"exposedUserNameLabel"] : nil;
        UILabel *lbl = KyoTokInnerNameLabel(exposed);
        if (lbl) KyoTokBindAndPaintNickLabel(lbl, YES, KyoTokUIDFromModel(author), NO);
    } @catch (__unused NSException *ex) {}
}

- (void)refreshTokenDrivenAppearance {
    %orig;
    @try {
        id comment = KyoTokReadIvarObj(self, "boundComment");
        id author = (comment && [comment respondsToSelector:@selector(author)]) ? [comment valueForKey:@"author"] : nil;
        UIView *exposed = [self respondsToSelector:@selector(exposedUserNameLabel)]
            ? [self valueForKey:@"exposedUserNameLabel"] : nil;
        UILabel *lbl = KyoTokInnerNameLabel(exposed);
        if (lbl) KyoTokBindAndPaintNickLabel(lbl, YES, KyoTokUIDFromModel(author), NO);

        UIView *replyView = KyoTokReadIvarObj(self, "replyUserLabel");
        UILabel *replyLbl = KyoTokInnerNameLabel(replyView);
        if (replyLbl && !replyView.hidden) {
            KyoTokBindAndPaintNickLabel(replyLbl, YES, nil, NO);
        }
    } @catch (__unused NSException *ex) {}
}

- (void)prepareForReuse {
    %orig;
    @try {
        UIView *exposed = [self respondsToSelector:@selector(exposedUserNameLabel)]
            ? [self valueForKey:@"exposedUserNameLabel"] : nil;
        UILabel *lbl = KyoTokInnerNameLabel(exposed);
        if (lbl) KyoTokResetNickLabelForReuse(lbl);

        UIView *replyView = KyoTokReadIvarObj(self, "replyUserLabel");
        UILabel *replyLbl = KyoTokInnerNameLabel(replyView);
        if (replyLbl) KyoTokResetNickLabelForReuse(replyLbl);
    } @catch (__unused NSException *ex) {}
}

- (void)layoutSubviews {
    %orig;
    @try {
        UIView *exposed = [self respondsToSelector:@selector(exposedUserNameLabel)]
            ? [self valueForKey:@"exposedUserNameLabel"] : nil;
        UILabel *lbl = KyoTokInnerNameLabel(exposed);
        if (lbl) {
            if ([KyoTokSettings boolForKey:@"nick_gradient"] ||
                objc_getAssociatedObject(lbl, KyoTokNickOrigColorKey)) {
                id comment = KyoTokReadIvarObj(self, "boundComment");
                id author = (comment && [comment respondsToSelector:@selector(author)]) ? [comment valueForKey:@"author"] : nil;
                KyoTokBindAndPaintNickLabel(lbl, YES, KyoTokUIDFromModel(author), NO);
            }
        }
        UIView *replyView = KyoTokReadIvarObj(self, "replyUserLabel");
        UILabel *replyLbl = KyoTokInnerNameLabel(replyView);
        if (replyLbl && !replyView.hidden) {
            if ([KyoTokSettings boolForKey:@"nick_gradient"] ||
                objc_getAssociatedObject(replyLbl, KyoTokNickOrigColorKey)) {
                KyoTokBindAndPaintNickLabel(replyLbl, YES, nil, NO);
            }
        }
    } @catch (__unused NSException *ex) {}
}

%end

%end

%group NickGradientExtraHooks

%hook AWEIMMessageTitleView

- (void)configWithViewModel:(id)viewModel {
    %orig(viewModel);
    KyoTokPaintMessageTitleView((AWEIMMessageTitleView *)self);
}

- (void)p_configTitleLabel {
    %orig;
    KyoTokPaintMessageTitleView((AWEIMMessageTitleView *)self);
}

- (void)p_configSubtitleLabel {
    %orig;
    KyoTokPaintMessageTitleView((AWEIMMessageTitleView *)self);
}

- (void)layoutSubviews {
    %orig;
    UILabel *lbl = KyoTokReadIvarObj(self, "_titleLabel");
    if (![KyoTokSettings boolForKey:@"nick_gradient"] &&
        (!lbl || !objc_getAssociatedObject(lbl, KyoTokNickOrigColorKey))) {
        return;
    }
    KyoTokPaintMessageTitleView((AWEIMMessageTitleView *)self);
}

%end

%hook TTKProfileExternalInfoAccountNickNameComponent

- (void)updateUI {
    %orig;
    KyoTokPaintProfileNickComponent(self);
}

- (void)p_applyNicknameDisplayText:(NSString *)text forceRelayout:(BOOL)force {
    %orig(text, force);
    KyoTokPaintProfileNickComponent(self);
}

- (void)p_applyOtherPageNicknameWithText:(NSString *)text font:(UIFont *)font twoLines:(BOOL)twoLines {
    %orig(text, font, twoLines);
    KyoTokPaintProfileNickComponent(self);
}

%end

%hook TTKProfileExternalInfoUserNameComponent

- (void)updateUI {
    %orig;
    KyoTokPaintProfileUserNameComponent(self);
}

- (void)p_applyUsernameTitle:(NSString *)title {
    %orig(title);
    KyoTokPaintProfileUserNameComponent(self);
}

%end

%hook AWESwitchAccountProfileInfoTitleView

- (void)setTitle:(NSString *)title {
    %orig(title);
    UILabel *lbl = [self respondsToSelector:@selector(nicknameTitleLabel)]
        ? [self nicknameTitleLabel]
        : ([self respondsToSelector:@selector(titleLabel)] ? [self titleLabel] : nil);
    if ([lbl isKindOfClass:[UILabel class]]) {
        KyoTokBindAndPaintNickLabel(lbl, YES, KyoTokUIDFromModel(KyoTokCurrentLoginUser()), YES);
    }
}

- (void)p_applyTitleLabelStyle {
    %orig;
    UILabel *lbl = [self respondsToSelector:@selector(nicknameTitleLabel)]
        ? [self nicknameTitleLabel]
        : ([self respondsToSelector:@selector(titleLabel)] ? [self titleLabel] : nil);
    if ([lbl isKindOfClass:[UILabel class]]) {
        KyoTokBindAndPaintNickLabel(lbl, YES, KyoTokUIDFromModel(KyoTokCurrentLoginUser()), YES);
    }
}

- (void)applyNicknameLayoutWithText:(NSString *)text
                               font:(UIFont *)font
                           twoLines:(BOOL)twoLines
                     availableWidth:(double)width {
    %orig(text, font, twoLines, width);
    UILabel *lbl = [self respondsToSelector:@selector(nicknameTitleLabel)]
        ? [self nicknameTitleLabel]
        : ([self respondsToSelector:@selector(titleLabel)] ? [self titleLabel] : nil);
    if ([lbl isKindOfClass:[UILabel class]]) {
        KyoTokBindAndPaintNickLabel(lbl, YES, KyoTokUIDFromModel(KyoTokCurrentLoginUser()), YES);
    }
}

- (void)layoutSubviews {
    %orig;
    UILabel *lbl = [self respondsToSelector:@selector(nicknameTitleLabel)]
        ? [self nicknameTitleLabel]
        : ([self respondsToSelector:@selector(titleLabel)] ? [self titleLabel] : nil);
    if ([lbl isKindOfClass:[UILabel class]]) {
        if ([KyoTokSettings boolForKey:@"nick_gradient"] ||
            objc_getAssociatedObject(lbl, KyoTokNickOrigColorKey)) {
            KyoTokBindAndPaintNickLabel(lbl, YES, KyoTokUIDFromModel(KyoTokCurrentLoginUser()), YES);
        }
    }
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

- (void)prepareForReuse {
    %orig;
    @try {
        UIView *chatView = KyoTokReadIvarObj(self, "_chatView");
        UILabel *lbl = KyoTokFindInboxCellNameLabel(chatView);
        if (lbl) KyoTokResetNickLabelForReuse(lbl);
    } @catch (__unused NSException *ex) {}
}

- (void)layoutSubviews {
    %orig;
    @try {
        UIView *chatView = KyoTokReadIvarObj(self, "_chatView");
        UILabel *lbl = KyoTokFindInboxCellNameLabel(chatView);
        if (!lbl) return;
        if (![KyoTokSettings boolForKey:@"nick_gradient"] &&
            !objc_getAssociatedObject(lbl, KyoTokNickOrigColorKey)) {
            return;
        }
        id chat = [self respondsToSelector:@selector(chat)] ? [self chat] : nil;
        KyoTokBindAndPaintNickLabel(lbl, YES, KyoTokPeerUIDFromChatModel(chat), NO);
    } @catch (__unused NSException *ex) {}
}

%end

%hook AWEIMChatListStateCellContentView

- (void)configureWith:(id)model configuration:(id)config {
    %orig(model, config);
    @try {
        UILabel *lbl = KyoTokFindInboxCellNameLabel((UIView *)self);
        if (!lbl) return;
        if (![KyoTokSettings boolForKey:@"nick_gradient"] &&
            !objc_getAssociatedObject(lbl, KyoTokNickOrigColorKey)) {
            return;
        }
        NSString *peerUID = KyoTokPeerUIDFromChatModel(model);
        if (!peerUID.length && model && [model respondsToSelector:@selector(chat)]) {
            peerUID = KyoTokPeerUIDFromChatModel([model valueForKey:@"chat"]);
        }
        if (!peerUID.length) {
            UIView *cur = self.superview;
            for (int up = 0; cur && up < 5; up++, cur = cur.superview) {
                if ([cur respondsToSelector:@selector(chat)]) {
                    peerUID = KyoTokPeerUIDFromChatModel([cur valueForKey:@"chat"]);
                    if (peerUID.length) break;
                }
            }
        }
        KyoTokBindAndPaintNickLabel(lbl, YES, peerUID, NO);
    } @catch (__unused NSException *ex) {}
}

- (void)inboxCellPrepareForReuse {
    %orig;
    @try {
        UILabel *lbl = KyoTokFindInboxCellNameLabel((UIView *)self);
        if (lbl) KyoTokResetNickLabelForReuse(lbl);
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
    for (NSNotificationName name in @[ UIApplicationDidBecomeActiveNotification, UIApplicationDidEnterBackgroundNotification,
                                       UIAccessibilityReduceMotionStatusDidChangeNotification ]) {
        [NSNotificationCenter.defaultCenter addObserverForName:name object:nil queue:NSOperationQueue.mainQueue
                                                   usingBlock:^(__unused NSNotification *note) { KyoTokApplyLiveNickGradients(); }];
    }
}
