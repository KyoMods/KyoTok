%config(generator=internal);
#import "KyoTokHooksPrivate.h"

static const void *KyoTokCaptionCopyGestureKey = &KyoTokCaptionCopyGestureKey;
static const void *KyoTokChatTimeLabelKey = &KyoTokChatTimeLabelKey;
static BOOL KyoTokBypassGhostRead = NO;

static NSString *KyoTokFormatChatTime(double timestamp) {
    if (timestamp <= 0.0) return nil;
    double seconds = (timestamp > 1e11) ? (timestamp / 1000.0) : timestamp;
    if (seconds < 978307200.0) return nil;
    static NSDateFormatter *formatter;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        formatter = [NSDateFormatter new];
        formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        formatter.dateFormat = @"HH:mm";
    });
    NSDate *date = [NSDate dateWithTimeIntervalSince1970:seconds];
    @synchronized(formatter) {
        return [formatter stringFromDate:date];
    }
}

void KyoTokUpdateChatTimestampForCell(AWEIMUserMessageCellView *cell) {
    if (!cell) return;
    UILabel *label = objc_getAssociatedObject(cell, KyoTokChatTimeLabelKey);
    if (![KyoTokSettings boolForKey:@"chat_timestamps"]) {
        label.hidden = YES;
        return;
    }

    AWEIMMessage *msg = nil;
    if ([cell respondsToSelector:@selector(message)]) {
        msg = [cell message];
    }
    if (!msg && [cell respondsToSelector:@selector(cellViewModel)]) {
        AWEIMMessageBaseCellViewModel *vm = [cell cellViewModel];
        if ([vm respondsToSelector:@selector(message)]) {
            msg = [vm message];
        }
        if (!msg && [vm respondsToSelector:@selector(getUnderlyingMessage)]) {
            msg = [vm getUnderlyingMessage];
        }
    }
    double ts = 0.0;
    if (msg) {
        if ([msg respondsToSelector:@selector(createTimeInterval)]) {
            ts = [msg createTimeInterval];
        }
        if (ts <= 0.0 && [msg respondsToSelector:@selector(createTime)]) {
            ts = (double)[msg createTime];
        }
    }
    NSString *timeText = KyoTokFormatChatTime(ts);
    if (!timeText.length) {
        label.hidden = YES;
        return;
    }

    UIView *bubble = nil;
    if ([cell respondsToSelector:@selector(displayBubbleView)]) {
        bubble = [cell displayBubbleView];
    }
    if ((!bubble || bubble.hidden || CGRectIsEmpty(bubble.bounds)) &&
        [cell respondsToSelector:@selector(mainBubbleView)]) {
        bubble = [cell mainBubbleView];
    }
    if (!bubble || bubble.hidden || CGRectIsEmpty(bubble.bounds) || !bubble.superview) {
        label.hidden = YES;
        return;
    }

    if (!label) {
        label = [[UILabel alloc] initWithFrame:CGRectZero];
        label.font = [UIFont monospacedDigitSystemFontOfSize:10.0 weight:UIFontWeightMedium];
        label.userInteractionEnabled = NO;
        label.textAlignment = NSTextAlignmentCenter;
        [cell addSubview:label];
        objc_setAssociatedObject(cell, KyoTokChatTimeLabelKey, label, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    BOOL dark = (cell.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);
    label.textColor = dark ? [UIColor colorWithWhite:1.0 alpha:0.46]
                           : [UIColor colorWithWhite:0.0 alpha:0.42];
    label.text = timeText;
    label.hidden = NO;

    CGSize sz = [label sizeThatFits:CGSizeMake(56.0, 14.0)];
    CGFloat w = ceil(sz.width) + 2.0;
    CGFloat h = ceil(sz.height);
    CGRect bubbleRect = [cell convertRect:bubble.bounds fromView:bubble];
    CGFloat cellW = cell.bounds.size.width;
    CGFloat cellH = cell.bounds.size.height;
    if (cellW <= 20.0 || cellH <= 10.0) {
        label.hidden = YES;
        return;
    }

    BOOL isRightBubble = (CGRectGetMidX(bubbleRect) > cellW * 0.5);
    CGFloat x = isRightBubble ? (bubbleRect.origin.x - w - 5.0) : (CGRectGetMaxX(bubbleRect) + 5.0);
    x = fmin(fmax(x, 4.0), fmax(4.0, cellW - w - 4.0));
    CGFloat y = CGRectGetMaxY(bubbleRect) - h - 2.0;
    y = fmin(fmax(y, 2.0), fmax(2.0, cellH - h - 2.0));
    label.frame = CGRectMake(floor(x), floor(y), w, h);
    [cell bringSubviewToFront:label];
}


void KyoTokMarkAllChatsAsRead(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSMutableArray<TIMOConversation *> *unread = [NSMutableArray array];
        for (TIMOConversation *conv in [KyoTokActiveConversations() allObjects]) {
            if ([conv respondsToSelector:@selector(unreadCount)] &&
                [conv unreadCount] > 0 &&
                ![unread containsObject:conv]) {
                [unread addObject:conv];
            }
        }
        for (TIMOConversationsDataSource *ds in [KyoTokActiveConversationSources() allObjects]) {
            if (![ds respondsToSelector:@selector(currentConversations)]) continue;
            NSArray *list = [ds currentConversations];
            if (![list isKindOfClass:[NSArray class]]) continue;
            for (id item in list) {
                if ([item respondsToSelector:@selector(unreadCount)] &&
                    [item respondsToSelector:@selector(markAllMessagesAsReadWithMode:completion:)] &&
                    [(TIMOConversation *)item unreadCount] > 0 &&
                    ![unread containsObject:item]) {
                    [unread addObject:(TIMOConversation *)item];
                }
            }
        }

        if (unread.count == 0) {
            [KyoTokGlassPanel showToast:@"Непрочитанных чатов нет"];
            return;
        }

        KyoTokBypassGhostRead = YES;
        NSUInteger marked = 0;
        for (TIMOConversation *conv in unread) {
            [conv markAllMessagesAsReadWithMode:0 completion:nil];
            marked++;
        }
        KyoTokBypassGhostRead = NO;

        [KyoTokGlassPanel showToast:[NSString stringWithFormat:@"Прочитано чатов: %lu", (unsigned long)marked]];
    });
}


static void KyoTokInstallCaptionLongPressIfNeeded(AWEPlayInteractionDescriptionLabel *label) {
    if (!label) return;
    if ([KyoTokSettings boolForKey:@"copy_text"]) {
        label.userInteractionEnabled = YES;
    }
    if (!objc_getAssociatedObject(label, KyoTokCaptionCopyGestureKey)) {
        UILongPressGestureRecognizer *lp =
            [[UILongPressGestureRecognizer alloc] initWithTarget:label
                                                          action:@selector(kyotok_handleCaptionLongPress:)];
        lp.minimumPressDuration = 0.35;
        lp.cancelsTouchesInView = YES;
        [label addGestureRecognizer:lp];
        objc_setAssociatedObject(label, KyoTokCaptionCopyGestureKey, lp, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}


#pragma mark - Ghost & Privacy Hooks (Read Receipts, Stories, Typing Status)

%group GhostHooks

// Only block the outgoing network read-receipt RPC (TIMPBAutoFallbackRequest),
// NOT TIMOConversation local read state — otherwise unread badges stay stuck locally.
%hook TIMPBAutoFallbackRequest

- (void)markConversationAsRead:(id)arg {
    if (!KyoTokBypassGhostRead && [KyoTokSettings boolForKey:@"ghost_read"]) {
        return;
    }
    %orig(arg);
}

- (void)markConversationsAsRead:(id)arg {
    if (!KyoTokBypassGhostRead && [KyoTokSettings boolForKey:@"ghost_read"]) {
        return;
    }
    %orig(arg);
}

%end

%hook TTKStoryNetworkService

+ (void)reportStoryViewedWithStoryID:(id)storyID uid:(id)uid completion:(void (^)(id))completion {
    if ([KyoTokSettings boolForKey:@"ghost_read"]) {
        if (completion) completion(nil);
        return;
    }
    %orig(storyID, uid, completion);
}

+ (void)reportStoryViewedWithStoryID:(id)storyID uid:(id)uid unlocked:(id)unlocked completion:(void (^)(id))completion {
    if ([KyoTokSettings boolForKey:@"ghost_read"]) {
        if (completion) completion(nil);
        return;
    }
    %orig(storyID, uid, unlocked, completion);
}

+ (void)reportViewHighlightCollectionWithCollectionID:(id)collectionID completion:(void (^)(id))completion {
    if ([KyoTokSettings boolForKey:@"ghost_read"]) {
        if (completion) completion(nil);
        return;
    }
    %orig(collectionID, completion);
}

%end

%hook TTKStoryManager

- (void)markStoryReaded:(id)story {
    if ([KyoTokSettings boolForKey:@"ghost_read"]) {
        return;
    }
    %orig(story);
}

%end

%hook AWEIMBaseSingleConversationFeatureConfig

- (id)sendTypingIndicatorSignalFeatureModel {
    if ([KyoTokSettings boolForKey:@"ghost_typing"]) {
        return nil;
    }
    return %orig;
}

%end

%hook AWEIMBaseGroupConversationFeatureConfig

- (id)sendTypingIndicatorSignalFeatureModel {
    if ([KyoTokSettings boolForKey:@"ghost_typing"]) {
        return nil;
    }
    return %orig;
}

%end

%hook AWEIMPublicGroupConversationFeatureConfig

- (id)sendTypingIndicatorSignalFeatureModel {
    if ([KyoTokSettings boolForKey:@"ghost_typing"]) {
        return nil;
    }
    return %orig;
}

%end

%hook AWEIMStrangerConversationFeatureConfig

- (id)sendTypingIndicatorSignalFeatureModel {
    if ([KyoTokSettings boolForKey:@"ghost_typing"]) {
        return nil;
    }
    return %orig;
}

%end

%end

#pragma mark - Format & Copy Hooks (Full Numbers, Exact Dates, Copy Captions & Comments)

%group FormatCopyHooks

%hook AWEInternationalFormatter

+ (id)formatedNumber:(NSInteger)number {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number);
}

+ (id)formatedNumber:(NSInteger)number policy:(NSUInteger)policy {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number, policy);
}

+ (id)formatedNumber:(NSInteger)number policy:(NSUInteger)policy shortVersion:(BOOL)shortVersion {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number, policy, shortVersion);
}

+ (id)formatedLargeNumber:(NSInteger)number {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number);
}

+ (id)formatedLargeNumber:(NSInteger)number shortVersion:(BOOL)shortVersion {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number, shortVersion);
}

%end

%hook AWEExtensionInternationalFormatter

+ (id)stringWithNumber:(NSInteger)number {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number);
}

+ (id)stringWithNumber:(NSInteger)number policy:(NSUInteger)policy {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number, policy);
}

%end

%hook ACCInternationalFormatter

+ (id)formatedNumber:(NSInteger)number {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number);
}

+ (id)formatedNumber:(NSInteger)number policy:(NSUInteger)policy {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number, policy);
}

%end

%hook BDLocalization

+ (id)formatCompactNumber:(id)number
                formatter:(id)formatter
                precision:(NSInteger)precision
               retainZero:(BOOL)retainZero {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && [number isKindOfClass:[NSNumber class]]) {
        double d = [(NSNumber *)number doubleValue];
        if (d >= 1000.0 && d < 9e15) {
            return KyoTokFormatExactNumber((NSInteger)llround(d));
        }
    }
    return %orig(number, formatter, precision, retainZero);
}

+ (id)formatCompactNumber:(id)number
                formatter:(id)formatter
          externalPattern:(id)pattern
                precision:(NSInteger)precision
               retainZero:(BOOL)retainZero {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && [number isKindOfClass:[NSNumber class]]) {
        double d = [(NSNumber *)number doubleValue];
        if (d >= 1000.0 && d < 9e15) {
            return KyoTokFormatExactNumber((NSInteger)llround(d));
        }
    }
    return %orig(number, formatter, pattern, precision, retainZero);
}

+ (id)formatInteger:(NSInteger)number formatOptions:(id)options {
    id orig = %orig(number, options);
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000 &&
        KyoTokLooksLikeAbbreviatedCount(orig)) {
        return KyoTokFormatExactNumber(number);
    }
    return orig;
}

+ (id)formatInteger:(NSInteger)number formatOptions:(id)options precision:(NSInteger)precision {
    id orig = %orig(number, options, precision);
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000 &&
        KyoTokLooksLikeAbbreviatedCount(orig)) {
        return KyoTokFormatExactNumber(number);
    }
    return orig;
}

+ (id)formatInteger:(NSInteger)number
      formatOptions:(id)options
          precision:(NSInteger)precision
         retainZero:(BOOL)retainZero {
    id orig = %orig(number, options, precision, retainZero);
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000 &&
        KyoTokLooksLikeAbbreviatedCount(orig)) {
        return KyoTokFormatExactNumber(number);
    }
    return orig;
}

%end

%hook TUXLocaleFormatUtils

+ (id)formatNumber:(id)number config:(id)config locale:(id)locale {
    id orig = %orig(number, config, locale);
    if ([KyoTokSettings boolForKey:@"full_numbers"] && [number isKindOfClass:[NSNumber class]] &&
        KyoTokLooksLikeAbbreviatedCount(orig)) {
        double d = [(NSNumber *)number doubleValue];
        if (d >= 1000.0 && d < 9e15) {
            return KyoTokFormatExactNumber((NSInteger)llround(d));
        }
    }
    return orig;
}

%end

%hook TIKTOKProfileSocialStatisticView

- (id)formatNumberCount:(id)number {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && [number isKindOfClass:[NSNumber class]]) {
        NSInteger val = [(NSNumber *)number integerValue];
        if (val >= 1000) {
            return KyoTokFormatExactNumber(val);
        }
    }
    return %orig(number);
}

%end

%hook TIKTOKSocialStatisticViewController

- (id)formatedNumberString:(NSInteger)number {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number);
}

%end

%hook TTKCommentCountFormatter

+ (id)formatNumberByCurrentLocale:(NSInteger)number {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number);
}

+ (id)localizeCompactFormat:(NSInteger)number {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number);
}

+ (id)localizeCount:(NSInteger)number isCompact:(BOOL)isCompact {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number, isCompact);
}

+ (id)likeWithCount:(NSInteger)number {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number);
}

%end

%hook TTKInboxCountFormatter

+ (id)formattedCount:(NSInteger)number {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number);
}

%end

%hook AWEDateTimeFormatter

+ (id)formattedDateForTimestamp:(double)ts {
    if ([KyoTokSettings boolForKey:@"exact_dates"]) {
        NSString *formatted = KyoTokFormatExactTimestamp(ts);
        if (formatted) return formatted;
    }
    return %orig(ts);
}

+ (id)formattedDateForCommentTimestamp:(double)ts {
    if ([KyoTokSettings boolForKey:@"exact_dates"]) {
        NSString *formatted = KyoTokFormatExactTimestamp(ts);
        if (formatted) return formatted;
    }
    return %orig(ts);
}

+ (id)formattedDateForTSingleFeedTimestamp:(double)ts {
    if ([KyoTokSettings boolForKey:@"exact_dates"]) {
        NSString *formatted = KyoTokFormatExactTimestamp(ts);
        if (formatted) return formatted;
    }
    return %orig(ts);
}

+ (id)formattedDateForSearchTimestamp:(double)ts {
    if ([KyoTokSettings boolForKey:@"exact_dates"]) {
        NSString *formatted = KyoTokFormatExactTimestamp(ts);
        if (formatted) return formatted;
    }
    return %orig(ts);
}

+ (id)formattedDateForSearchNewStyleTimestamp:(double)ts {
    if ([KyoTokSettings boolForKey:@"exact_dates"]) {
        NSString *formatted = KyoTokFormatExactTimestamp(ts);
        if (formatted) return formatted;
    }
    return %orig(ts);
}

+ (id)formattedDateForInsStyleTimestamp:(double)ts {
    if ([KyoTokSettings boolForKey:@"exact_dates"]) {
        NSString *formatted = KyoTokFormatExactTimestamp(ts);
        if (formatted) return formatted;
    }
    return %orig(ts);
}

+ (id)formattedDateForFullPagePreviewTimestamp:(double)ts {
    if ([KyoTokSettings boolForKey:@"exact_dates"]) {
        NSString *formatted = KyoTokFormatExactTimestamp(ts);
        if (formatted) return formatted;
    }
    return %orig(ts);
}

+ (id)formattedDateForTimestampForNotice:(double)ts {
    if ([KyoTokSettings boolForKey:@"exact_dates"]) {
        NSString *formatted = KyoTokFormatExactTimestamp(ts);
        if (formatted) return formatted;
    }
    return %orig(ts);
}

%end

%hook AWEExtensionDateFormatter

+ (id)formattedDateForTimestamp:(double)ts {
    if ([KyoTokSettings boolForKey:@"exact_dates"]) {
        NSString *formatted = KyoTokFormatExactTimestamp(ts);
        if (formatted) return formatted;
    }
    return %orig(ts);
}

+ (id)formattedDateForTSingleFeedTimestamp:(double)ts {
    if ([KyoTokSettings boolForKey:@"exact_dates"]) {
        NSString *formatted = KyoTokFormatExactTimestamp(ts);
        if (formatted) return formatted;
    }
    return %orig(ts);
}

%end

%hook AWEPlayInteractionDescriptionLabel

- (void)setTextLayout:(id)layout {
    %orig(layout);
    KyoTokInstallCaptionLongPressIfNeeded(self);
}

- (void)setAttributedText:(NSAttributedString *)text {
    %orig(text);
    KyoTokInstallCaptionLongPressIfNeeded(self);
}

- (void)setText:(NSString *)text {
    %orig(text);
    KyoTokInstallCaptionLongPressIfNeeded(self);
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = %orig(point, event);
    if (!hit && [KyoTokSettings boolForKey:@"copy_text"] &&
        !self.hidden && self.alpha > 0.01 && [self pointInside:point withEvent:event]) {
        return self;
    }
    return hit;
}

%new(v@:@)
- (void)kyotok_handleCaptionLongPress:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateBegan) return;
    if (![KyoTokSettings boolForKey:@"copy_text"]) return;

    NSString *raw = nil;
    if ([self respondsToSelector:@selector(textLayout)]) {
        id layout = [self textLayout];
        if ([layout respondsToSelector:@selector(text)]) {
            NSAttributedString *attr = [(KyoTokYYTextLayoutLike *)layout text];
            if ([attr isKindOfClass:[NSAttributedString class]]) {
                raw = attr.string;
            }
        }
    }
    if (!raw.length && [self respondsToSelector:@selector(attributedText)]) {
        raw = [self attributedText].string;
    }
    if (!raw.length && [self respondsToSelector:@selector(text)]) {
        raw = [self text];
    }
    NSString *trimmed = [raw stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!trimmed.length) return;

    UIPasteboard.generalPasteboard.string = trimmed;
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [haptic impactOccurred];
    [KyoTokGlassPanel showToast:@"Описание скопировано"];
}

%end

%hook TTKCommentCellInteractorDelegator

- (void)cell:(id)cell didLongPressComment:(id)comment userInfo:(id)userInfo {
    if ([KyoTokSettings boolForKey:@"copy_text"] && [comment respondsToSelector:@selector(content)]) {
        NSString *raw = [(AWECommentModel *)comment content];
        NSString *trimmed = [raw stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (trimmed.length > 0) {
            UIPasteboard.generalPasteboard.string = trimmed;
            UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
            [haptic impactOccurred];
            [KyoTokGlassPanel showToast:@"Комментарий скопирован"];
        }
    }
    %orig(cell, comment, userInfo);
}

%end

%end


%group SwiftFormatHooks

%hook TUXNumberFormatter

+ (id)formatInteger:(NSInteger)number {
    id orig = %orig(number);
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000 &&
        KyoTokLooksLikeAbbreviatedCount(orig)) {
        return KyoTokFormatExactNumber(number);
    }
    return orig;
}

+ (id)formatInteger:(NSInteger)number config:(id)config {
    id orig = %orig(number, config);
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000 &&
        KyoTokLooksLikeAbbreviatedCount(orig)) {
        return KyoTokFormatExactNumber(number);
    }
    return orig;
}

+ (id)formatInteger:(NSInteger)number config:(id)config locale:(id)locale {
    id orig = %orig(number, config, locale);
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000 &&
        KyoTokLooksLikeAbbreviatedCount(orig)) {
        return KyoTokFormatExactNumber(number);
    }
    return orig;
}

%end

%hook TUXPartialCapabilityProvider

- (id)formatWithInteger:(NSInteger)number config:(id)config locale:(id)locale {
    id orig = %orig(number, config, locale);
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000 &&
        KyoTokLooksLikeAbbreviatedCount(orig)) {
        return KyoTokFormatExactNumber(number);
    }
    return orig;
}

%end

%hook TTKSearchNumberFormatter

+ (id)formatCount:(NSInteger)number {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number);
}

+ (id)formatEnglishCount:(NSInteger)number {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number);
}

+ (id)formatPhotoTextCount:(NSInteger)number {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number);
}

+ (id)formatCountWithABTest:(NSInteger)number {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number);
}

+ (id)formatCountWithABTest:(NSInteger)number enablePolicyDefault:(BOOL)flag {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        return KyoTokFormatExactNumber(number);
    }
    return %orig(number, flag);
}

%end

%end

%group ChatHooks

%hook TIMOConversationsDataSource

- (void)updateCurrentConversations:(id)convs notifyWithUpdate:(id)update updateReason:(NSInteger)reason {
    [KyoTokActiveConversationSources() addObject:self];
    if ([convs isKindOfClass:[NSArray class]]) {
        for (id conv in (NSArray *)convs) {
            if ([conv respondsToSelector:@selector(markAllMessagesAsReadWithMode:completion:)]) {
                [KyoTokActiveConversations() addObject:(TIMOConversation *)conv];
            }
        }
    }
    %orig(convs, update, reason);
}

- (void)setCurrentConversations:(id)convs {
    if ([convs isKindOfClass:[NSArray class]]) {
        [KyoTokActiveConversationSources() addObject:self];
        for (id conv in (NSArray *)convs) {
            if ([conv respondsToSelector:@selector(markAllMessagesAsReadWithMode:completion:)]) {
                [KyoTokActiveConversations() addObject:(TIMOConversation *)conv];
            }
        }
    }
    %orig(convs);
}

%end

%hook AWEIMUserMessageCellView

- (void)p_configWithCellViewModel:(id)vm oldCellViewModel:(id)oldVM {
    %orig(vm, oldVM);
    [KyoTokActiveChatCells() addObject:self];
    KyoTokUpdateChatTimestampForCell(self);
}

- (void)layoutSubviews {
    %orig;
    [KyoTokActiveChatCells() addObject:self];
    KyoTokUpdateChatTimestampForCell(self);
}

- (void)prepareForReuse {
    %orig;
    UILabel *label = objc_getAssociatedObject(self, KyoTokChatTimeLabelKey);
    label.hidden = YES;
}

%end

%end



void KyoTokInitSocialHooks(void) {
    %init(GhostHooks);
    %init(ChatHooks);
    %init(FormatCopyHooks);
    %init(SwiftFormatHooks,
          TUXNumberFormatter = objc_getClass("_TtC8TUXSwift18TUXNumberFormatter"),
          TUXPartialCapabilityProvider = objc_getClass("_TtC14TUXIntegration28TUXPartialCapabilityProvider"),
          TTKSearchNumberFormatter = objc_getClass("_TtC16TikTokSearchImpl24TTKSearchNumberFormatter"));
}
