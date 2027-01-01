%config(generator=internal);
#import "KyoTokHooksPrivate.h"

static const void *KyoTokCaptionCopyGestureKey = &KyoTokCaptionCopyGestureKey;
static const void *KyoTokChatTimeLabelKey = &KyoTokChatTimeLabelKey;
static __thread BOOL KyoTokBypassGhostRead = NO;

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
        for (TIMOConversation *conv in KyoTokWeakAll(KyoTokActiveConversations())) {
            if ([conv respondsToSelector:@selector(unreadCount)] &&
                [conv unreadCount] > 0 &&
                ![unread containsObject:conv]) {
                [unread addObject:conv];
            }
        }
        for (TIMOConversationsDataSource *ds in KyoTokWeakAll(KyoTokActiveConversationSources())) {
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
            [KyoTokGlassPanel showToast:KyoTokL(@"Непрочитанных чатов нет", @"No unread chats")];
            return;
        }

        KyoTokBypassGhostRead = YES;
        NSUInteger marked = 0;
        for (TIMOConversation *conv in unread) {
            [conv markAllMessagesAsReadWithMode:0 completion:nil];
            marked++;
        }
        KyoTokBypassGhostRead = NO;

        [KyoTokGlassPanel showToast:[NSString stringWithFormat:KyoTokL(@"Прочитано чатов: %lu", @"Marked %lu chats read"), (unsigned long)marked]];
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
    [KyoTokGlassPanel showToast:KyoTokL(@"Описание скопировано", @"Caption copied")];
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
            [KyoTokGlassPanel showToast:KyoTokL(@"Комментарий скопирован", @"Comment copied")];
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
    KyoTokWeakAdd(KyoTokActiveConversationSources(), self);
    if ([convs isKindOfClass:[NSArray class]]) {
        for (id conv in (NSArray *)convs) {
            if ([conv respondsToSelector:@selector(markAllMessagesAsReadWithMode:completion:)]) {
                KyoTokWeakAdd(KyoTokActiveConversations(), (TIMOConversation *)conv);
            }
        }
    }
    %orig(convs, update, reason);
}

- (void)setCurrentConversations:(id)convs {
    if ([convs isKindOfClass:[NSArray class]]) {
        KyoTokWeakAdd(KyoTokActiveConversationSources(), self);
        for (id conv in (NSArray *)convs) {
            if ([conv respondsToSelector:@selector(markAllMessagesAsReadWithMode:completion:)]) {
                KyoTokWeakAdd(KyoTokActiveConversations(), (TIMOConversation *)conv);
            }
        }
    }
    %orig(convs);
}

%end

%hook AWEIMUserMessageCellView

- (void)p_configWithCellViewModel:(id)vm oldCellViewModel:(id)oldVM {
    %orig(vm, oldVM);
    KyoTokWeakAdd(KyoTokActiveChatCells(), self);
    KyoTokUpdateChatTimestampForCell(self);
}

- (void)layoutSubviews {
    %orig;
    KyoTokWeakAdd(KyoTokActiveChatCells(), self);
    KyoTokUpdateChatTimestampForCell(self);
}

- (void)prepareForReuse {
    %orig;
    UILabel *label = objc_getAssociatedObject(self, KyoTokChatTimeLabelKey);
    label.hidden = YES;
}

%end

%end

#pragma mark - Auto-Streak Renewal & Sticker Cache

static BOOL KyoTokAutoStreakBusy = NO;
static NSUInteger KyoTokAutoStreakGen = 0;

static NSMutableDictionary<NSString *, NSNumber *> *KyoTokConversationScenes(void) {
    static NSMutableDictionary<NSString *, NSNumber *> *map;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        map = [NSMutableDictionary dictionary];
    });
    return map;
}

static NSMutableDictionary<NSString *, id> *KyoTokStickerCache(void) {
    static NSMutableDictionary<NSString *, id> *cache;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cache = [NSMutableDictionary dictionary];
    });
    return cache;
}

static NSHashTable<id> *KyoTokFavStickerManagers(void) {
    static NSHashTable<id> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

static NSHashTable<id> *KyoTokRecentStickerProviders(void) {
    static NSHashTable<id> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

static NSString *KyoTokFirstHTTPStringInObject(id obj) {
    if (!obj) return nil;
    if ([obj isKindOfClass:[NSString class]]) {
        NSString *s = (NSString *)obj;
        return [s hasPrefix:@"http"] ? s : nil;
    }
    if ([obj isKindOfClass:[NSArray class]]) {
        for (id item in (NSArray *)obj) {
            if ([item isKindOfClass:[NSString class]] && [(NSString *)item hasPrefix:@"http"]) {
                return (NSString *)item;
            }
        }
    }
    if ([obj isKindOfClass:[NSDictionary class]]) {
        NSDictionary *dict = (NSDictionary *)obj;
        for (NSString *key in @[ @"url_list", @"URLList", @"originURLList", @"origin_url_list", @"urlList", @"url", @"uri" ]) {
            NSString *found = KyoTokFirstHTTPStringInObject(dict[key]);
            if (found.length) return found;
        }
    }
    return nil;
}

static NSString *KyoTokExtractURLStringFromURLModel(id urlModel) {
    if (!urlModel) return nil;
    if ([urlModel isKindOfClass:[NSString class]] ||
        [urlModel isKindOfClass:[NSArray class]] ||
        [urlModel isKindOfClass:[NSDictionary class]]) {
        return KyoTokFirstHTTPStringInObject(urlModel);
    }
    NSArray<NSArray *> *lists = @[];
    @try {
        NSMutableArray *found = [NSMutableArray array];
        if ([urlModel respondsToSelector:@selector(originURLList)]) {
            id list = [(AWEURLModel *)urlModel originURLList];
            if ([list isKindOfClass:[NSArray class]]) [found addObject:list];
        }
        if ([urlModel respondsToSelector:@selector(URLList)]) {
            id list = [(AWEURLModel *)urlModel URLList];
            if ([list isKindOfClass:[NSArray class]]) [found addObject:list];
        }
        lists = found;
    } @catch (__unused NSException *ex) {
        return nil;
    }
    for (NSArray *list in lists) {
        for (id item in list) {
            if ([item isKindOfClass:[NSString class]] && [(NSString *)item hasPrefix:@"http"]) {
                return (NSString *)item;
            }
        }
    }
    return nil;
}

static NSString *KyoTokStringFromIDValue(id raw) {
    if ([raw isKindOfClass:[NSString class]] && [(NSString *)raw length] > 0) {
        return (NSString *)raw;
    }
    if ([raw isKindOfClass:[NSNumber class]] && [(NSNumber *)raw longLongValue] > 0) {
        return [(NSNumber *)raw stringValue];
    }
    return nil;
}

static BOOL KyoTokSelectorReturnsObject(id obj, SEL sel) {
    Method m = class_getInstanceMethod([obj class], sel);
    if (!m) return NO;
    char ret[8] = {0};
    method_getReturnType(m, ret, sizeof(ret));
    return ret[0] == '@';
}

static NSString *KyoTokStickerIDString(id item) {
    if (!item) return nil;
    if ([item isKindOfClass:[NSDictionary class]]) {
        NSDictionary *dict = (NSDictionary *)item;
        for (NSString *key in @[ @"id", @"sticker_id", @"stickerID", @"stickerId", @"identifier" ]) {
            NSString *sid = KyoTokStringFromIDValue(dict[key]);
            if (sid.length) return sid;
        }
        id baseDict = dict[@"base"];
        if ([baseDict isKindOfClass:[NSDictionary class]]) {
            for (NSString *key in @[ @"id", @"sticker_id", @"stickerID", @"stickerId" ]) {
                NSString *sid = KyoTokStringFromIDValue(((NSDictionary *)baseDict)[key]);
                if (sid.length) return sid;
            }
        }
        return nil;
    }
    @try {
        if ([item respondsToSelector:@selector(stickerID)]) {
            if (KyoTokSelectorReturnsObject(item, @selector(stickerID))) {
                NSString *sid = KyoTokStringFromIDValue([(KyoTokIMStickerItem *)item stickerID]);
                if (sid.length) return sid;
            } else {
                long long sid = [(KyoTokIMStickerBase *)item stickerID];
                if (sid > 0) return [NSString stringWithFormat:@"%lld", sid];
            }
        }
        if ([item respondsToSelector:@selector(identifier)] &&
            KyoTokSelectorReturnsObject(item, @selector(identifier))) {
            NSString *sid = KyoTokStringFromIDValue([(AWEIMStickerModel *)item identifier]);
            if (sid.length) return sid;
        }
        if ([item respondsToSelector:@selector(base)] &&
            KyoTokSelectorReturnsObject(item, @selector(base))) {
            id base = [(KyoTokIMStickerItem *)item base];
            if ([base respondsToSelector:@selector(stickerID)]) {
                if (KyoTokSelectorReturnsObject(base, @selector(stickerID))) {
                    NSString *sid = KyoTokStringFromIDValue([(KyoTokIMStickerItem *)base stickerID]);
                    if (sid.length) return sid;
                } else {
                    long long sid = [(KyoTokIMStickerBase *)base stickerID];
                    if (sid > 0) return [NSString stringWithFormat:@"%lld", sid];
                }
            }
        }
    } @catch (__unused NSException *ex) {}
    return nil;
}

static NSString *KyoTokStickerNameString(id item) {
    if (!item) return @"Стикер";
    if ([item isKindOfClass:[NSDictionary class]]) {
        NSDictionary *dict = (NSDictionary *)item;
        for (NSString *key in @[ @"name", @"display_name", @"displayName", @"title" ]) {
            id val = dict[key];
            if ([val isKindOfClass:[NSString class]] && [(NSString *)val length] > 0) {
                return (NSString *)val;
            }
        }
        id baseDict = dict[@"base"];
        if ([baseDict isKindOfClass:[NSDictionary class]]) {
            id title = ((NSDictionary *)baseDict)[@"title"] ?: ((NSDictionary *)baseDict)[@"name"];
            if ([title isKindOfClass:[NSString class]] && [(NSString *)title length] > 0) {
                return (NSString *)title;
            }
        }
        return @"Стикер";
    }
    @try {
        if ([item respondsToSelector:@selector(name)] && KyoTokSelectorReturnsObject(item, @selector(name))) {
            id name = [(KyoTokIMStickerItem *)item name];
            if ([name isKindOfClass:[NSString class]] && [(NSString *)name length] > 0) {
                return (NSString *)name;
            }
        }
        if ([item respondsToSelector:@selector(displayName)] && KyoTokSelectorReturnsObject(item, @selector(displayName))) {
            id name = [(AWEIMStickerModel *)item displayName];
            if ([name isKindOfClass:[NSString class]] && [(NSString *)name length] > 0) {
                return (NSString *)name;
            }
        }
        if ([item respondsToSelector:@selector(base)] && KyoTokSelectorReturnsObject(item, @selector(base))) {
            id base = [(KyoTokIMStickerItem *)item base];
            if ([base respondsToSelector:@selector(title)] && KyoTokSelectorReturnsObject(base, @selector(title))) {
                id title = [(KyoTokIMStickerBase *)base title];
                if ([title isKindOfClass:[NSString class]] && [(NSString *)title length] > 0) {
                    return (NSString *)title;
                }
            }
        }
    } @catch (__unused NSException *ex) {}
    return @"Стикер";
}

static NSString *KyoTokStickerThumbURL(id item) {
    if (!item) return nil;
    if ([item isKindOfClass:[NSDictionary class]]) {
        NSDictionary *dict = (NSDictionary *)item;
        for (NSString *key in @[ @"static_url", @"animate_url", @"thumbnail", @"image", @"url_model", @"url" ]) {
            NSString *u = KyoTokFirstHTTPStringInObject(dict[key]);
            if (u.length) return u;
        }
        id baseDict = dict[@"base"];
        if ([baseDict isKindOfClass:[NSDictionary class]]) {
            for (NSString *key in @[ @"thumbnail", @"image", @"static_url", @"animate_url" ]) {
                NSString *u = KyoTokFirstHTTPStringInObject(((NSDictionary *)baseDict)[key]);
                if (u.length) return u;
            }
        }
        return nil;
    }
    @try {
        if ([item respondsToSelector:@selector(urlModel)] && KyoTokSelectorReturnsObject(item, @selector(urlModel))) {
            NSString *u = KyoTokExtractURLStringFromURLModel([(KyoTokIMStickerItem *)item urlModel]);
            if (u.length) return u;
        }
        if ([item respondsToSelector:@selector(staticURLModel)] && KyoTokSelectorReturnsObject(item, @selector(staticURLModel))) {
            NSString *u = KyoTokExtractURLStringFromURLModel([(AWEIMStickerModel *)item staticURLModel]);
            if (u.length) return u;
        }
        if ([item respondsToSelector:@selector(animateURLModel)] && KyoTokSelectorReturnsObject(item, @selector(animateURLModel))) {
            NSString *u = KyoTokExtractURLStringFromURLModel([(AWEIMStickerModel *)item animateURLModel]);
            if (u.length) return u;
        }
        if ([item respondsToSelector:@selector(base)] && KyoTokSelectorReturnsObject(item, @selector(base))) {
            id base = [(KyoTokIMStickerItem *)item base];
            if ([base respondsToSelector:@selector(thumbnail)] && KyoTokSelectorReturnsObject(base, @selector(thumbnail))) {
                NSString *u = KyoTokExtractURLStringFromURLModel([(KyoTokIMStickerBase *)base thumbnail]);
                if (u.length) return u;
            }
            if ([base respondsToSelector:@selector(image)] && KyoTokSelectorReturnsObject(base, @selector(image))) {
                NSString *u = KyoTokExtractURLStringFromURLModel([(KyoTokIMStickerBase *)base image]);
                if (u.length) return u;
            }
        }
    } @catch (__unused NSException *ex) {}
    return nil;
}

static void KyoTokCacheStickerItem(id item) {
    NSString *sid = KyoTokStickerIDString(item);
    if (!sid.length) return;
    NSMutableDictionary<NSString *, id> *cache = KyoTokStickerCache();
    @synchronized(cache) {
        if (cache.count >= 240 && !cache[sid]) {
            [cache removeAllObjects];
        }
        // Prefer real model objects over raw dictionaries when both exist.
        id existing = cache[sid];
        if (!existing || ([existing isKindOfClass:[NSDictionary class]] && ![item isKindOfClass:[NSDictionary class]])) {
            cache[sid] = item;
        }
    }
}

static void KyoTokCollectStickersFromObjectDepth(id source, NSMutableArray<NSDictionary *> *outList, NSMutableSet<NSString *> *seenIDs, NSUInteger depth) {
    if (!source || depth > 4) return;
    if ([source isKindOfClass:[NSData class]]) {
        @try {
            id parsed = [NSJSONSerialization JSONObjectWithData:(NSData *)source options:0 error:nil];
            if (parsed) KyoTokCollectStickersFromObjectDepth(parsed, outList, seenIDs, depth + 1);
        } @catch (__unused NSException *ex) {}
        return;
    }
    if ([source isKindOfClass:[NSString class]]) {
        NSString *str = (NSString *)source;
        if (str.length > 2 && ([str hasPrefix:@"{"] || [str hasPrefix:@"["])) {
            NSData *data = [str dataUsingEncoding:NSUTF8StringEncoding];
            if (data.length > 2) {
                @try {
                    id parsed = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
                    if (parsed) KyoTokCollectStickersFromObjectDepth(parsed, outList, seenIDs, depth + 1);
                } @catch (__unused NSException *ex) {}
            }
        }
        return;
    }
    if ([source isKindOfClass:[NSDictionary class]]) {
        NSDictionary *dict = (NSDictionary *)source;
        NSString *sid = KyoTokStickerIDString(dict);
        if (sid.length > 0) {
            KyoTokCacheStickerItem(dict);
            if (outList && ![seenIDs containsObject:sid]) {
                [seenIDs addObject:sid];
                [outList addObject:@{
                    @"id": sid,
                    @"name": KyoTokStickerNameString(dict) ?: @"Стикер",
                    @"url": KyoTokStickerThumbURL(dict) ?: @"",
                }];
            }
            return;
        }
        for (id val in dict.allValues) {
            KyoTokCollectStickersFromObjectDepth(val, outList, seenIDs, depth + 1);
        }
        return;
    }

    NSArray *items = nil;
    if ([source isKindOfClass:[NSArray class]]) {
        items = (NSArray *)source;
    } else if ([source isKindOfClass:[NSSet class]]) {
        items = [(NSSet *)source allObjects];
    } else {
        // Single sticker model object directly.
        NSString *sid = KyoTokStickerIDString(source);
        if (sid.length > 0) {
            KyoTokCacheStickerItem(source);
            if (outList && ![seenIDs containsObject:sid]) {
                [seenIDs addObject:sid];
                [outList addObject:@{
                    @"id": sid,
                    @"name": KyoTokStickerNameString(source) ?: @"Стикер",
                    @"url": KyoTokStickerThumbURL(source) ?: @"",
                }];
            }
        }
        return;
    }

    for (id item in items) {
        if ([item isKindOfClass:[NSData class]] || [item isKindOfClass:[NSString class]] ||
            [item isKindOfClass:[NSArray class]] || [item isKindOfClass:[NSSet class]]) {
            KyoTokCollectStickersFromObjectDepth(item, outList, seenIDs, depth + 1);
            continue;
        }
        NSString *sid = KyoTokStickerIDString(item);
        if (!sid.length) {
            if ([item isKindOfClass:[NSDictionary class]]) {
                KyoTokCollectStickersFromObjectDepth(item, outList, seenIDs, depth + 1);
            }
            continue;
        }
        KyoTokCacheStickerItem(item);
        if (!outList || [seenIDs containsObject:sid]) continue;
        [seenIDs addObject:sid];
        NSString *name = KyoTokStickerNameString(item);
        NSString *url = KyoTokStickerThumbURL(item) ?: @"";
        [outList addObject:@{
            @"id": sid,
            @"name": name ?: @"Стикер",
            @"url": url,
        }];
    }
}

static void KyoTokCollectStickersFromObject(id source, NSMutableArray<NSDictionary *> *outList, NSMutableSet<NSString *> *seenIDs) {
    KyoTokCollectStickersFromObjectDepth(source, outList, seenIDs, 0);
}

static id KyoTokSharedRecentStickerProvider(void) {
    NSArray *existing = KyoTokWeakAll(KyoTokRecentStickerProviders());
    if (existing.count > 0) return existing.lastObject;
    static id sharedProv = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class cls = objc_getClass("_TtC17TikTokIMImplSwift32StickersRecentSentProviderIMImpl");
        if (cls) {
            @try {
                sharedProv = [[cls alloc] init];
            } @catch (__unused NSException *ex) {}
        }
    });
    return sharedProv;
}

static void KyoTokHarvestCachedStickers(NSMutableArray<NSDictionary *> *outList, NSMutableSet<NSString *> *seenIDs) {
    // 1. Official StickersRecentSentProviderIMImpl (safe Swift->ObjC bridged array).
    NSUInteger beforeProv = seenIDs.count;
    id prov = KyoTokSharedRecentStickerProvider();
    if (prov && [prov respondsToSelector:@selector(getRecentStickerList)]) {
        @try {
            id list = [(KyoTokRecentSentStickerProvider *)prov getRecentStickerList];
            KyoTokCollectStickersFromObject(list, outList, seenIDs);
        } @catch (__unused NSException *ex) {}
    }
    NSUInteger provCount = seenIDs.count - beforeProv;

    // 2. Persistent StickerStorage getters (recent + favorites only).
    NSUInteger beforeStorage = seenIDs.count;
    Class storageCls = objc_getClass("_TtC15TikTokIMSticker14StickerStorage");
    if (storageCls) {
        @try {
            if ([storageCls respondsToSelector:@selector(im_getRecentSentStickers)]) {
                KyoTokCollectStickersFromObject([(id)storageCls im_getRecentSentStickers], outList, seenIDs);
            }
            if ([storageCls respondsToSelector:@selector(im_getFavStickerList)]) {
                KyoTokCollectStickersFromObject([(id)storageCls im_getFavStickerList], outList, seenIDs);
            }
            if ([storageCls respondsToSelector:@selector(im_getFavoriteList)]) {
                KyoTokCollectStickersFromObject([(id)storageCls im_getFavoriteList], outList, seenIDs);
            }
        } @catch (__unused NSException *ex) {}
    }
    NSUInteger storageCount = seenIDs.count - beforeStorage;

    // 3. Live favorite sticker managers captured via hook.
    NSUInteger beforeFav = seenIDs.count;
    for (id favMgr in KyoTokWeakAll(KyoTokFavStickerManagers())) {
        @try {
            if ([favMgr respondsToSelector:@selector(dataSource)]) {
                id ds = [(KyoTokIMStickerFavoriteDataManager *)favMgr dataSource];
                KyoTokCollectStickersFromObject(ds, outList, seenIDs);
            }
        } @catch (__unused NSException *ex) {}
    }
    NSUInteger favCount = seenIDs.count - beforeFav;

    // 4. Any already-cached sticker items seen this session.
    NSUInteger beforeCache = seenIDs.count;
    NSMutableDictionary<NSString *, id> *cache = KyoTokStickerCache();
    NSArray *cachedItems = nil;
    @synchronized(cache) {
        cachedItems = cache.allValues;
    }
    KyoTokCollectStickersFromObject(cachedItems, outList, seenIDs);
    NSUInteger cacheCount = seenIDs.count - beforeCache;

    if (outList) {
        os_log(OS_LOG_DEFAULT,
               "KyoTok stickers harvest total=%lu (prov=%lu storage=%lu fav=%lu cache=%lu)",
               (unsigned long)outList.count,
               (unsigned long)provCount,
               (unsigned long)storageCount,
               (unsigned long)favCount,
               (unsigned long)cacheCount);
    }
}

void KyoTokLoadUserStickers(void (^completion)(NSArray<NSDictionary *> *items)) {
    dispatch_async(dispatch_get_main_queue(), ^{
        BOOL triggeredFetch = NO;
        id prov = KyoTokSharedRecentStickerProvider();
        if (prov && [prov respondsToSelector:@selector(getRecentStickerListWithRefreshIfNeeded:)]) {
            @try {
                [(KyoTokRecentSentStickerProvider *)prov getRecentStickerListWithRefreshIfNeeded:^(id list) {
                    NSMutableSet<NSString *> *s = [NSMutableSet set];
                    KyoTokCollectStickersFromObject(list, nil, s);
                }];
                triggeredFetch = YES;
            } @catch (__unused NSException *ex) {}
        }
        for (id favMgr in KyoTokWeakAll(KyoTokFavStickerManagers())) {
            if ([favMgr respondsToSelector:@selector(preloadFavoriteList)]) {
                @try {
                    [(KyoTokIMStickerFavoriteDataManager *)favMgr preloadFavoriteList];
                    triggeredFetch = YES;
                } @catch (__unused NSException *ex) {}
            }
        }

        NSMutableArray<NSDictionary *> *list = [NSMutableArray array];
        NSMutableSet<NSString *> *seen = [NSMutableSet set];
        KyoTokHarvestCachedStickers(list, seen);

        if (list.count == 0 && triggeredFetch) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.85 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                NSMutableArray<NSDictionary *> *retryList = [NSMutableArray array];
                NSMutableSet<NSString *> *retrySeen = [NSMutableSet set];
                KyoTokHarvestCachedStickers(retryList, retrySeen);
                if (completion) completion([retryList copy]);
            });
            return;
        }
        if (completion) completion([list copy]);
    });
}

static BOOL KyoTokConversationHasOngoingStreak(NSString *cid) {
    if (!cid.length) return NO;
    Class streakSvc = objc_getClass("AWEStreakService");
    if (!streakSvc || ![streakSvc respondsToSelector:@selector(getStreakModelWithConversationID:scene:)]) {
        return NO;
    }

    Class calcInfoCls = objc_getClass("_TtC17TikTokIMImplSwift25StreakStatusCalculateInfo");
    Class calcToolCls = objc_getClass("_TtC17TikTokIMImplSwift27StreakStatusCalculateToolV2");
    Class statusUtilsCls = objc_getClass("_TtC17TikTokIMImplSwift17StreakStatusUtils");

    NSMutableArray<NSNumber *> *scenes = [NSMutableArray array];
    NSNumber *learned = nil;
    NSMutableDictionary<NSString *, NSNumber *> *sceneMap = KyoTokConversationScenes();
    @synchronized(sceneMap) {
        learned = sceneMap[cid];
    }
    if (learned) [scenes addObject:learned];
    for (NSNumber *candidate in @[ @0, @1, @2 ]) {
        if (![scenes containsObject:candidate]) [scenes addObject:candidate];
    }

    NSTimeInterval nowSec = [[NSDate date] timeIntervalSince1970];
    for (NSNumber *sceneNum in scenes) {
        AWEStreakBusinessModel *bizModel = nil;
        @try {
            bizModel = [(id)streakSvc getStreakModelWithConversationID:cid scene:sceneNum.integerValue];
        } @catch (__unused NSException *ex) {
            continue;
        }
        if (!bizModel) continue;
        if ([bizModel respondsToSelector:@selector(isEmptyModel)] && [bizModel isEmptyModel]) {
            continue;
        }

        id calcInfo = KyoTokReadObjectIvar(bizModel, "$__lazy_storage_$_calculateInfo");
        if (!calcInfo && calcInfoCls && [calcInfoCls instancesRespondToSelector:@selector(initWithStreakValue:)]) {
            id rawStreak = KyoTokReadObjectIvar(bizModel, "streakModel");
            if (rawStreak) {
                @try {
                    calcInfo = [[calcInfoCls alloc] initWithStreakValue:rawStreak];
                } @catch (__unused NSException *ex) {}
            }
        }
        if (!calcInfo) continue;

        long long endAt = 0;
        if ([calcInfo respondsToSelector:@selector(endAt)]) {
            endAt = [(KyoTokStreakCalcInfo *)calcInfo endAt];
        }
        if (endAt <= 0) continue;

        long long anchor = (endAt > 100000000000LL)
            ? (long long)llround(nowSec * 1000.0)
            : (long long)llround(nowSec);

        if (calcToolCls && statusUtilsCls &&
            [calcToolCls respondsToSelector:@selector(getStreakStatusWithInfo:anchorTime:)] &&
            [statusUtilsCls respondsToSelector:@selector(isOngoing:)]) {
            @try {
                NSInteger status = [(id)calcToolCls getStreakStatusWithInfo:calcInfo anchorTime:anchor];
                if ([(id)statusUtilsCls isOngoing:status]) {
                    return YES;
                }
            } @catch (__unused NSException *ex) {}
        } else if (endAt > anchor) {
            return YES;
        }
    }
    return NO;
}

static BOOL KyoTokSendNativeTikTokFireToConversation(TIMOConversation *conv, id chatModel) {
    if (!conv || ![conv respondsToSelector:@selector(identifier)]) return NO;
    NSString *cid = [conv identifier];
    if (!cid.length) return NO;

    Class vmCls = objc_getClass("AWEIMLightInteractionEntranceViewModel");
    Class ctxCls = objc_getClass("AWEIMLightInteractionSendContext");
    Class cfgCls = objc_getClass("AWEIMLightInteractionConfigModel");
    if (!vmCls || !ctxCls || !cfgCls) return NO;

    NSMutableArray<AWEIMLightInteractionConfigModel *> *candidates = [NSMutableArray array];

    // 1. Prefer TikTok's own light-interaction config for this chat model if it's a streak/fire interaction.
    Class liSvcCls = objc_getClass("AWEIMChatListCellLightInteractionService");
    if (chatModel && liSvcCls && [liSvcCls respondsToSelector:@selector(getLightInteractionConfigWithChatModel:)]) {
        @try {
            AWEIMLightInteractionConfigModel *chatCfg = [liSvcCls getLightInteractionConfigWithChatModel:chatModel];
            NSString *iname = (chatCfg && [chatCfg respondsToSelector:@selector(interactionName)]) ? [chatCfg interactionName] : nil;
            if (iname.length > 0 &&
                ([iname.lowercaseString containsString:@"fire"] ||
                 [iname.lowercaseString containsString:@"streak"] ||
                 [iname.lowercaseString containsString:@"nudge"])) {
                [candidates addObject:chatCfg];
            }
        } @catch (__unused NSException *ex) {}
    }

    // 2. Explicit TikTok native streak fire / nudge interaction names.
    for (NSString *name in @[ @"dm_streaks_fire", @"streak_remind", @"dm_nudge" ]) {
        @try {
            AWEIMLightInteractionConfigModel *cfg = [[cfgCls alloc] init];
            if ([cfg respondsToSelector:@selector(setInteractionName:)]) {
                [cfg setInteractionName:name];
                [candidates addObject:cfg];
            }
        } @catch (__unused NSException *ex) {}
    }

    BOOL isGroup = [conv respondsToSelector:@selector(isGroupChat)] ? [conv isGroupChat] : NO;
    for (AWEIMLightInteractionConfigModel *cfg in candidates) {
        @try {
            AWEIMLightInteractionEntranceViewModel *vm = [[vmCls alloc] initWithEntranceConfig:cfg];
            id resModel = (vm && [vm respondsToSelector:@selector(resourceModel)]) ? [vm resourceModel] : nil;
            NSString *iname = [cfg respondsToSelector:@selector(interactionName)] ? [cfg interactionName] : @"";
            if (!vm || !resModel) continue;

            AWEIMLightInteractionSendContext *ctx = [[ctxCls alloc] init];
            if ([ctx respondsToSelector:@selector(setConversationId:)]) [ctx setConversationId:cid];
            if ([ctx respondsToSelector:@selector(setInteractionName:)]) [ctx setInteractionName:iname];
            if ([ctx respondsToSelector:@selector(setIsGroupChat:)]) [ctx setIsGroupChat:isGroup];
            if ([ctx respondsToSelector:@selector(setNeedPermisson:)]) [ctx setNeedPermisson:NO];
            if ([ctx respondsToSelector:@selector(setNeedVibration:)]) [ctx setNeedVibration:NO];
            if ([ctx respondsToSelector:@selector(setEntranceShowToast:)]) [ctx setEntranceShowToast:NO];
            if ([ctx respondsToSelector:@selector(setEnterFrom:)]) [ctx setEnterFrom:@"notification_page"];

            if ([vm respondsToSelector:@selector(sendLightInteractionMessageWithContext:withCompletion:)]) {
                [vm sendLightInteractionMessageWithContext:ctx withCompletion:nil];
                os_log(OS_LOG_DEFAULT, "KyoTok native TikTok fire sent via '%{public}@' to %{public}@", iname, cid);
                return YES;
            }
        } @catch (NSException *ex) {
            os_log_error(OS_LOG_DEFAULT, "KyoTok native fire failed: %{public}@", ex.reason ?: @"?");
        }
    }
    return NO;
}

static BOOL KyoTokSendStreakPayloadToConversation(TIMOConversation *conv, id chatModel, NSString *mode, NSString *emojiText, NSString *stickerID) {
    if (!conv) return NO;

    // 0. Default "🔥" mode: send TikTok's native streak fire light-interaction first.
    BOOL isDefaultFire = ![mode isEqualToString:@"sticker"] &&
                         (emojiText.length == 0 || [emojiText isEqualToString:@"🔥"]);
    if (isDefaultFire) {
        if (KyoTokSendNativeTikTokFireToConversation(conv, chatModel)) {
            return YES;
        }
    }

    Class sendCtrlCls = objc_getClass("AWEIMSendMessageController");
    if (!sendCtrlCls || ![sendCtrlCls respondsToSelector:@selector(sharedInstance)]) return NO;
    AWEIMSendMessageController *ctrl = [sendCtrlCls sharedInstance];
    if (!ctrl || ![ctrl respondsToSelector:@selector(sendMessage:conversation:)]) return NO;

    id sendModel = nil;

    // 1. Sticker mode if user picked a TikTok sticker and we have its live IMStickerItem.
    if ([mode isEqualToString:@"sticker"] && stickerID.length > 0) {
        id stickerObj = nil;
        NSMutableDictionary<NSString *, id> *cache = KyoTokStickerCache();
        @synchronized(cache) {
            stickerObj = cache[stickerID];
        }
        if (!stickerObj) {
            NSMutableSet<NSString *> *seen = [NSMutableSet set];
            KyoTokHarvestCachedStickers(nil, seen);
            @synchronized(cache) {
                stickerObj = cache[stickerID];
            }
        }
        Class creatorCls = objc_getClass("_TtC17TikTokIMImplSwift31AWEIMStickerMessageModelCreater");
        if (stickerObj && ![stickerObj isKindOfClass:[NSDictionary class]] && creatorCls &&
            [creatorCls respondsToSelector:@selector(createStickerMessageWith:messageSource:fromScene:usernameForNudge:)]) {
            @try {
                sendModel = [(id)creatorCls createStickerMessageWith:stickerObj
                                                       messageSource:0
                                                           fromScene:0
                                                    usernameForNudge:nil];
            } @catch (NSException *ex) {
                os_log_error(OS_LOG_DEFAULT, "KyoTok streak sticker model failed: %{public}@", ex.reason ?: @"?");
            }
        }
    }

    // 2. Custom emoji/text or fallback text message (🔥 by default).
    if (!sendModel) {
        NSString *text = emojiText.length > 0 ? emojiText : @"🔥";
        Class contentCls = objc_getClass("AWEIMTextMessageContent");
        Class textModelCls = objc_getClass("AWEIMSendTextMessageModel");
        if (!contentCls || !textModelCls) return NO;
        @try {
            AWEIMTextMessageContent *content = [[contentCls alloc] initWithText:text];
            if (content) {
                sendModel = [[textModelCls alloc] initWithContent:content];
            }
        } @catch (NSException *ex) {
            os_log_error(OS_LOG_DEFAULT, "KyoTok streak text model failed: %{public}@", ex.reason ?: @"?");
            return NO;
        }
    }

    if (!sendModel) return NO;
    @try {
        id result = [ctrl sendMessage:sendModel conversation:conv];
        return result != nil;
    } @catch (NSException *ex) {
        os_log_error(OS_LOG_DEFAULT, "KyoTok streak sendMessage failed: %{public}@", ex.reason ?: @"?");
        return NO;
    }
}

static void KyoTokSendStreakBatch(NSArray<TIMOConversation *> *targets,
                                  NSDictionary<NSString *, id> *chatModelsByID,
                                  NSUInteger index,
                                  NSUInteger sentCount,
                                  NSString *mode,
                                  NSString *emojiText,
                                  NSString *stickerID,
                                  BOOL manual) {
    if (index >= targets.count) {
        KyoTokAutoStreakBusy = NO;
        if (sentCount > 0) {
            [KyoTokGlassPanel showToast:[NSString stringWithFormat:KyoTokL(@"Огоньки продлены: %lu", @"Streaks renewed: %lu"), (unsigned long)sentCount]];
        } else if (manual) {
            [KyoTokGlassPanel showToast:KyoTokL(@"Не удалось продлить огоньки", @"Could not renew streaks")];
        }
        return;
    }

    TIMOConversation *conv = targets[index];
    NSString *cid = [conv respondsToSelector:@selector(identifier)] ? [conv identifier] : nil;
    NSUInteger nextSent = sentCount;
    if (cid.length > 0 && ![KyoTokSettings hasSentStreakTodayForConversationID:cid]) {
        id chatModel = chatModelsByID[cid];
        BOOL ok = KyoTokSendStreakPayloadToConversation(conv, chatModel, mode, emojiText, stickerID);
        if (ok) {
            [KyoTokSettings markStreakSentForConversationID:cid];
            nextSent++;
            os_log(OS_LOG_DEFAULT, "KyoTok auto-streak sent to %{public}@ (mode=%{public}@)", cid, mode);
        }
    }

    if (index + 1 >= targets.count) {
        KyoTokSendStreakBatch(targets, chatModelsByID, index + 1, nextSent, mode, emojiText, stickerID, manual);
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.25 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        KyoTokSendStreakBatch(targets, chatModelsByID, index + 1, nextSent, mode, emojiText, stickerID, manual);
    });
}

void KyoTokRenewStreaksNow(BOOL manual) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!manual && ![KyoTokSettings boolForKey:@"auto_streak"]) return;
        if (KyoTokAutoStreakBusy) {
            if (manual) [KyoTokGlassPanel showToast:KyoTokL(@"Огоньки уже отправляются…", @"Renewing streaks…")];
            return;
        }

        // Gather all known conversations from weak registry, data sources, AND AWEIMInboxDataManager.
        NSMutableDictionary<NSString *, TIMOConversation *> *byID = [NSMutableDictionary dictionary];
        for (TIMOConversation *conv in KyoTokWeakAll(KyoTokActiveConversations())) {
            if (![conv respondsToSelector:@selector(identifier)]) continue;
            NSString *cid = [conv identifier];
            if (cid.length > 0) byID[cid] = conv;
        }
        for (TIMOConversationsDataSource *ds in KyoTokWeakAll(KyoTokActiveConversationSources())) {
            if (![ds respondsToSelector:@selector(currentConversations)]) continue;
            NSArray *list = [ds currentConversations];
            if (![list isKindOfClass:[NSArray class]]) continue;
            for (id obj in list) {
                if (![obj respondsToSelector:@selector(identifier)]) continue;
                NSString *cid = [(TIMOConversation *)obj identifier];
                if (cid.length > 0) byID[cid] = (TIMOConversation *)obj;
            }
        }

        NSUInteger inboxModelsCount = 0;
        NSMutableDictionary<NSString *, id> *chatModelsByID = [NSMutableDictionary dictionary];
        Class inboxMgrCls = objc_getClass("AWEIMInboxDataManager");
        if (inboxMgrCls && [inboxMgrCls respondsToSelector:@selector(sharedInstance)]) {
            @try {
                AWEIMInboxDataManager *inboxMgr = [inboxMgrCls sharedInstance];
                NSMutableArray *chats = [NSMutableArray array];
                if ([inboxMgr respondsToSelector:@selector(getAllChatModels)]) {
                    NSArray *all = [inboxMgr getAllChatModels];
                    if ([all isKindOfClass:[NSArray class]]) [chats addObjectsFromArray:all];
                }
                if ([inboxMgr respondsToSelector:@selector(getShareableChatModels)]) {
                    NSArray *shareable = [inboxMgr getShareableChatModels];
                    if ([shareable isKindOfClass:[NSArray class]]) [chats addObjectsFromArray:shareable];
                }
                if ([inboxMgr respondsToSelector:@selector(getRecentChatModelsWithLimitCount:)]) {
                    NSArray *recent = [inboxMgr getRecentChatModelsWithLimitCount:100];
                    if ([recent isKindOfClass:[NSArray class]]) [chats addObjectsFromArray:recent];
                }
                inboxModelsCount = chats.count;
                Class convCls = objc_getClass("TIMOConversation");
                for (id item in chats) {
                    AWEIMChatModel *chat = (AWEIMChatModel *)item;
                    NSString *cid = nil;
                    if ([chat respondsToSelector:@selector(ci_sessionId)]) cid = [chat ci_sessionId];
                    if (!cid.length && [chat respondsToSelector:@selector(sessionId)]) cid = [chat sessionId];
                    if (!cid.length) cid = KyoTokReadObjectIvar(chat, "_sessionId");
                    if (![cid isKindOfClass:[NSString class]] || cid.length == 0) continue;
                    if (!chatModelsByID[cid]) chatModelsByID[cid] = chat;
                    if (byID[cid]) continue;

                    TIMOConversation *conv = nil;
                    if ([chat respondsToSelector:@selector(conversation)]) {
                        id c = [chat conversation];
                        if (c && [c respondsToSelector:@selector(identifier)]) conv = (TIMOConversation *)c;
                    }
                    if (!conv && [chat respondsToSelector:@selector(previewConversation)]) {
                        id c = [chat previewConversation];
                        if (c && [c respondsToSelector:@selector(identifier)]) conv = (TIMOConversation *)c;
                    }
                    if (!conv) {
                        id c = KyoTokReadObjectIvar(chat, "_conversation");
                        if (c && [c respondsToSelector:@selector(identifier)]) conv = (TIMOConversation *)c;
                    }
                    if (!conv && convCls && [convCls respondsToSelector:@selector(instanceWithSDKInstance:conversationIdentifier:)]) {
                        id c = [convCls instanceWithSDKInstance:nil conversationIdentifier:cid];
                        if (c && [c respondsToSelector:@selector(identifier)]) conv = (TIMOConversation *)c;
                    }
                    if (conv) {
                        byID[cid] = conv;
                        KyoTokWeakAdd(KyoTokActiveConversations(), conv);
                    }
                }
            } @catch (NSException *ex) {
                os_log_error(OS_LOG_DEFAULT, "KyoTok inboxMgr scan failed: %{public}@", ex.reason ?: @"?");
            }
        }

        os_log(OS_LOG_DEFAULT, "KyoTok auto-streak scan convs=%lu inboxModels=%lu manual=%d",
               (unsigned long)byID.count, (unsigned long)inboxModelsCount, manual);

        if (byID.count == 0) {
            if (manual) {
                [KyoTokGlassPanel showToast:KyoTokL(@"Чаты ещё загружаются…", @"Chats still loading…")];
            }
            return;
        }

        NSMutableArray<TIMOConversation *> *targets = [NSMutableArray array];
        [byID enumerateKeysAndObjectsUsingBlock:^(NSString *cid, TIMOConversation *conv, BOOL *stop) {
            if ([conv respondsToSelector:@selector(isCurrentUserAParticipant)] &&
                ![conv isCurrentUserAParticipant]) {
                return;
            }
            if ([KyoTokSettings hasSentStreakTodayForConversationID:cid]) {
                return;
            }
            if (KyoTokConversationHasOngoingStreak(cid)) {
                [targets addObject:conv];
            }
        }];

        os_log(OS_LOG_DEFAULT, "KyoTok auto-streak ongoing targets=%lu", (unsigned long)targets.count);

        if (targets.count == 0) {
            if (manual) {
                [KyoTokGlassPanel showToast:KyoTokL(@"Активных огоньков для продления нет", @"No active streaks to renew")];
            }
            return;
        }

        NSString *mode = [KyoTokSettings streakMode];
        NSString *emoji = [KyoTokSettings streakEmoji];
        NSString *stickerID = [KyoTokSettings streakStickerID];
        KyoTokAutoStreakBusy = YES;
        os_log(OS_LOG_DEFAULT, "KyoTok auto-streak starting batch count=%lu mode=%{public}@",
               (unsigned long)targets.count, mode);
        KyoTokSendStreakBatch([targets copy], [chatModelsByID copy], 0, 0, mode, emoji, stickerID, manual);
    });
}

void KyoTokScheduleAutoStreakCheck(void) {
    if (![KyoTokSettings boolForKey:@"auto_streak"]) return;
    NSUInteger gen = ++KyoTokAutoStreakGen;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (gen != KyoTokAutoStreakGen) return;
        if (![KyoTokSettings boolForKey:@"auto_streak"]) return;
        KyoTokRenewStreaksNow(NO);
    });
}

%group StreakInfoHooks

%hook KyoTokInboxCellStreakInfoService

- (void)updateWithModel:(id)model {
    %orig(model);
    if (!model) return;
    @try {
        id convID = nil;
        if ([model respondsToSelector:NSSelectorFromString(@"conversationID")]) {
            convID = [model valueForKey:@"conversationID"];
        }
        id sceneObj = nil;
        if ([model respondsToSelector:NSSelectorFromString(@"scene")]) {
            sceneObj = [model valueForKey:@"scene"];
        }
        if ([convID isKindOfClass:[NSString class]] && [(NSString *)convID length] > 0) {
            NSMutableDictionary<NSString *, NSNumber *> *map = KyoTokConversationScenes();
            @synchronized(map) {
                map[(NSString *)convID] = [sceneObj isKindOfClass:[NSNumber class]] ? sceneObj : @0;
            }
        }
    } @catch (__unused NSException *ex) {}
}

%end

%end

%group FavStickerHooks

%hook KyoTokIMStickerFavoriteDataManager

- (void)setDataSource:(id)dataSource {
    %orig(dataSource);
    KyoTokWeakAdd(KyoTokFavStickerManagers(), self);
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    KyoTokCollectStickersFromObject(dataSource, nil, seen);
}

- (void)preloadFavoriteList {
    KyoTokWeakAdd(KyoTokFavStickerManagers(), self);
    %orig;
}

%end

%end

%group RecentStickerHooks

%hook KyoTokRecentSentStickerProvider

- (id)getRecentStickerList {
    KyoTokWeakAdd(KyoTokRecentStickerProviders(), self);
    id list = %orig;
    if (list) {
        NSMutableSet<NSString *> *seen = [NSMutableSet set];
        KyoTokCollectStickersFromObject(list, nil, seen);
    }
    return list;
}

- (void)getRecentStickerListWithRefreshIfNeeded:(void (^)(id list))completion {
    KyoTokWeakAdd(KyoTokRecentStickerProviders(), self);
    void (^wrapped)(id) = ^(id list) {
        if (list) {
            NSMutableSet<NSString *> *seen = [NSMutableSet set];
            KyoTokCollectStickersFromObject(list, nil, seen);
        }
        if (completion) completion(list);
    };
    %orig(wrapped);
}

%end

%end

%group MsgListVCHooks

%hook KyoTokIMMessageListVC

- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    @try {
        id conv = nil;
        if ([self respondsToSelector:@selector(conversation)]) {
            conv = [self conversation];
        }
        if (!conv && [self respondsToSelector:@selector(messageConversation)]) {
            conv = [self messageConversation];
        }
        if (conv && [conv respondsToSelector:@selector(identifier)]) {
            KyoTokWeakAdd(KyoTokActiveConversations(), conv);
        }
    } @catch (__unused NSException *ex) {}
}

%end

%end

%group ConvRegistryHooks

%hook TIMOConversation

- (void)setIdentifier:(NSString *)identifier {
    %orig(identifier);
    if (identifier.length > 0) {
        KyoTokWeakAdd(KyoTokActiveConversations(), self);
    }
}

- (void)applyAttributesFromModel:(id)model
                        coreInfo:(id)coreInfo
                        settings:(id)settings
          skipLastMessageRefresh:(BOOL)skipLast
          skipUnreadIndexRefresh:(BOOL)skipUnread
       useCachedConversationInfo:(BOOL)useCached {
    %orig(model, coreInfo, settings, skipLast, skipUnread, useCached);
    KyoTokWeakAdd(KyoTokActiveConversations(), self);
}

%end

%end

#pragma mark - Auto-Like & Auto-Repost Own Posts (New + Existing)

static BOOL KyoTokOwnBatchBusy = NO;
static BOOL KyoTokOwnBatchNeedsResweep = NO;
static NSUInteger KyoTokOwnSweepGen = 0;

static NSHashTable<id> *KyoTokOwnPostsDataManagers(void) {
    static NSHashTable<id> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

static NSMutableSet<NSString *> *KyoTokAutoLikedIDs(void) {
    static NSMutableSet<NSString *> *set;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        set = [NSMutableSet set];
    });
    return set;
}

static NSMutableSet<NSString *> *KyoTokInFlightLikeIDs(void) {
    static NSMutableSet<NSString *> *set;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        set = [NSMutableSet set];
    });
    return set;
}

static NSMutableSet<NSString *> *KyoTokInFlightRepostIDs(void) {
    static NSMutableSet<NSString *> *set;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        set = [NSMutableSet set];
    });
    return set;
}

static NSMutableSet<NSString *> *KyoTokPublishPipelineIDs(void) {
    static NSMutableSet<NSString *> *set;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        set = [NSMutableSet set];
    });
    return set;
}

static NSString * const KyoTokAutoRepostedDefaultsKey = @"KyoTok.autoRepostedIDs";

static BOOL KyoTokHasConfirmedLikedID(NSString *itemID) {
    if (!itemID.length) return YES;
    NSMutableSet<NSString *> *set = KyoTokAutoLikedIDs();
    @synchronized(set) {
        return [set containsObject:itemID];
    }
}

static void KyoTokMarkConfirmedLikedID(NSString *itemID) {
    if (!itemID.length) return;
    NSMutableSet<NSString *> *set = KyoTokAutoLikedIDs();
    @synchronized(set) {
        if (set.count > 400) [set removeAllObjects];
        [set addObject:itemID];
    }
}

static BOOL KyoTokHasAutoRepostedID(NSString *itemID) {
    if (!itemID.length) return YES;
    NSArray *arr = [NSUserDefaults.standardUserDefaults arrayForKey:KyoTokAutoRepostedDefaultsKey];
    return [arr isKindOfClass:[NSArray class]] && [arr containsObject:itemID];
}

static void KyoTokMarkAutoRepostedID(NSString *itemID) {
    if (!itemID.length) return;
    NSUserDefaults *ud = NSUserDefaults.standardUserDefaults;
    @synchronized(ud) {
        NSMutableArray *arr = [[ud arrayForKey:KyoTokAutoRepostedDefaultsKey] mutableCopy] ?: [NSMutableArray array];
        if (![arr containsObject:itemID]) {
            [arr addObject:itemID];
            if (arr.count > 400) {
                [arr removeObjectsInRange:NSMakeRange(0, arr.count - 400)];
            }
            [ud setObject:arr forKey:KyoTokAutoRepostedDefaultsKey];
        }
    }
}

static NSString *KyoTokOwnCurrentUserID(void) {
    Class svcCls = objc_getClass("AWEUserService");
    if (svcCls && [svcCls respondsToSelector:@selector(sharedService)]) {
        @try {
            AWEUserService *svc = [svcCls sharedService];
            AWEUserModel *me = [svc respondsToSelector:@selector(currentLoginUser)] ? [svc currentLoginUser] : nil;
            NSString *uid = [me respondsToSelector:@selector(userID)] ? [me userID] : nil;
            if (!uid.length && [me respondsToSelector:@selector(uid)]) uid = [me uid];
            if ([uid isKindOfClass:[NSString class]] && uid.length > 0) return uid;
        } @catch (__unused NSException *ex) {}
    }
    return nil;
}

static BOOL KyoTokIsNumericItemID(NSString *itemID) {
    if (![itemID isKindOfClass:[NSString class]] || itemID.length < 8) return NO;
    for (NSUInteger i = 0; i < itemID.length; i++) {
        unichar c = [itemID characterAtIndex:i];
        if (c < '0' || c > '9') return NO;
    }
    return YES;
}

static BOOL KyoTokIsEligibleOwnAweme(id obj, BOOL forRepost, NSString **outItemID) {
    if (!obj || ![obj respondsToSelector:@selector(itemID)]) return NO;
    AWEAwemeModel *aweme = (AWEAwemeModel *)obj;
    NSString *itemID = nil;
    @try {
        itemID = [aweme itemID];
    } @catch (__unused NSException *ex) {
        return NO;
    }
    if (!KyoTokIsNumericItemID(itemID)) return NO;

    @try {
        if ([aweme respondsToSelector:@selector(isDraft)] && [aweme isDraft]) return NO;
        if ([aweme respondsToSelector:@selector(isStory)] && [aweme isStory]) return NO;
        if ([aweme respondsToSelector:@selector(isTikTokStory)] && [aweme isTikTokStory]) return NO;
        if ([aweme respondsToSelector:@selector(isStoryCard)] && [aweme isStoryCard]) return NO;
        if ([aweme respondsToSelector:@selector(isStoryEntrance)] && [aweme isStoryEntrance]) return NO;
        if ([aweme respondsToSelector:@selector(isStoryPublishing)] && [aweme isStoryPublishing]) return NO;
        if ([aweme respondsToSelector:@selector(isStoryPublishFailed)] && [aweme isStoryPublishFailed]) return NO;
        if ([aweme respondsToSelector:@selector(now_isPublishFailed)] && [aweme now_isPublishFailed]) return NO;
        if ([aweme respondsToSelector:@selector(awemeType)]) {
            NSInteger type = [aweme awemeType];
            if (type == 220 || type == 230 || type == 250) return NO;
        }

        NSString *myUID = KyoTokOwnCurrentUserID();
        if (myUID.length > 0 && [aweme respondsToSelector:@selector(author)]) {
            AWEUserModel *author = [aweme author];
            NSString *authorUID = [author respondsToSelector:@selector(userID)] ? [author userID] : nil;
            if (!authorUID.length && [author respondsToSelector:@selector(uid)]) authorUID = [author uid];
            if ([authorUID isKindOfClass:[NSString class]] && authorUID.length > 0 &&
                ![authorUID isEqualToString:myUID]) {
                return NO;
            }
        }

        if ([aweme respondsToSelector:@selector(status)]) {
            AWEAwemeStatusModel *st = [aweme status];
            if (st) {
                if ([st respondsToSelector:@selector(deleted)] && [st deleted]) return NO;
                if ([st respondsToSelector:@selector(isProhibited)] && [st isProhibited]) return NO;
                if (forRepost) {
                    if (([st respondsToSelector:@selector(isPrivate)] && [st isPrivate]) ||
                        ([st respondsToSelector:@selector(isSelfSeeing)] && [st isSelfSeeing]) ||
                        ([st respondsToSelector:@selector(isNotPublic)] && [st isNotPublic])) {
                        return NO;
                    }
                }
            }
        }
    } @catch (__unused NSException *ex) {}

    if (outItemID) *outItemID = itemID;
    return YES;
}

static BOOL KyoTokAwemeAlreadyLikedByMe(AWEAwemeModel *aweme, NSString *itemID) {
    if (!aweme || !itemID.length) return YES;
    @try {
        if ([aweme respondsToSelector:@selector(userDigged)] && [aweme userDigged]) {
            KyoTokMarkConfirmedLikedID(itemID);
            return YES;
        }
    } @catch (__unused NSException *ex) {}
    return KyoTokHasConfirmedLikedID(itemID);
}

static BOOL KyoTokAwemeAlreadyRepostedByMe(AWEAwemeModel *aweme, NSString *itemID) {
    if (!itemID.length) return YES;
    if (KyoTokHasAutoRepostedID(itemID)) return YES;
    @try {
        if (aweme && [aweme respondsToSelector:@selector(upvoteInfo)]) {
            TTKUpvoteInfo *info = [aweme upvoteInfo];
            if (info && [info respondsToSelector:@selector(userUpvoted)] && [info userUpvoted]) {
                KyoTokMarkAutoRepostedID(itemID);
                return YES;
            }
        }
    } @catch (__unused NSException *ex) {}
    Class upvoteCls = objc_getClass("TTKUpvoteDataController");
    if (upvoteCls && [upvoteCls respondsToSelector:@selector(findCacheDataControllerWithAwemeId:)]) {
        @try {
            TTKUpvoteDataController *dc = [upvoteCls findCacheDataControllerWithAwemeId:itemID];
            if (dc) {
                if (([dc respondsToSelector:@selector(haveMyUpvote)] && [dc haveMyUpvote]) ||
                    ([dc respondsToSelector:@selector(haveMyVideoRepost)] && [dc haveMyVideoRepost])) {
                    KyoTokMarkAutoRepostedID(itemID);
                    return YES;
                }
            }
        } @catch (__unused NSException *ex) {}
    }
    return NO;
}

static void KyoTokPerformAutoLike(AWEAwemeModel *aweme,
                                  NSString *itemID,
                                  void (^completion)(BOOL didLike, BOOL retryable)) {
    if (!aweme || !itemID.length || KyoTokAwemeAlreadyLikedByMe(aweme, itemID)) {
        if (completion) completion(NO, NO);
        return;
    }

    NSMutableSet<NSString *> *inFlight = KyoTokInFlightLikeIDs();
    @synchronized(inFlight) {
        if ([inFlight containsObject:itemID]) {
            if (completion) completion(NO, NO);
            return;
        }
        [inFlight addObject:itemID];
    }

    __block BOOL finished = NO;
    void (^finish)(BOOL, BOOL) = ^(BOOL didLike, BOOL retryable) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (finished) return;
            finished = YES;
            @synchronized(inFlight) {
                [inFlight removeObject:itemID];
            }
            if (completion) completion(didLike, retryable);
        });
    };

    NSString *originItemID = nil;
    @try {
        if ([aweme respondsToSelector:@selector(originItemId)]) originItemID = [aweme originItemId];
    } @catch (__unused NSException *ex) {}
    NSString *targetOriginID = (originItemID.length > 0) ? originItemID : itemID;

    Class awemeMgrCls = objc_getClass("AWEAwemeManager");
    if (!awemeMgrCls ||
        ![awemeMgrCls respondsToSelector:@selector(interactAwemeItem:originItemWithID:action:adExtraData:referString:completion:)]) {
        finish(NO, NO);
        return;
    }

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(15.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        finish(NO, YES);
    });

    @try {
        // action:1 sends explicit digg (like), never toggles off an existing like.
        [(id)awemeMgrCls interactAwemeItem:aweme
                          originItemWithID:targetOriginID
                                    action:1
                               adExtraData:nil
                               referString:@"personal_homepage"
                                completion:^(id response, NSError *error) {
            if (!error) {
                KyoTokMarkConfirmedLikedID(itemID);
                dispatch_async(dispatch_get_main_queue(), ^{
                    if ([aweme respondsToSelector:@selector(setUserDigged:)]) {
                        [aweme setUserDigged:YES];
                    }
                });
                os_log(OS_LOG_DEFAULT, "KyoTok auto-like own %{public}@ succeeded resp=%{public}@",
                       itemID, response ? NSStringFromClass([response class]) : @"nil");
                finish(YES, NO);
            } else {
                os_log_error(OS_LOG_DEFAULT, "KyoTok auto-like own %{public}@ failed code=%ld err=%{public}@",
                             itemID, (long)error.code, error.localizedDescription ?: @"?");
                finish(NO, YES);
            }
        }];
    } @catch (NSException *ex) {
        os_log_error(OS_LOG_DEFAULT, "KyoTok auto-like exception: %{public}@", ex.reason ?: @"?");
        finish(NO, NO);
    }
}

static void KyoTokPerformAutoRepost(AWEAwemeModel *aweme,
                                    NSString *itemID,
                                    void (^completion)(BOOL didRepost, BOOL retryable)) {
    if (!aweme || !itemID.length || !KyoTokIsEligibleOwnAweme(aweme, YES, NULL) ||
        KyoTokAwemeAlreadyRepostedByMe(aweme, itemID)) {
        if (completion) completion(NO, NO);
        return;
    }

    NSMutableSet<NSString *> *inFlight = KyoTokInFlightRepostIDs();
    @synchronized(inFlight) {
        if ([inFlight containsObject:itemID]) {
            if (completion) completion(NO, NO);
            return;
        }
        [inFlight addObject:itemID];
    }

    __block BOOL finished = NO;
    void (^finish)(BOOL, BOOL) = ^(BOOL didRepost, BOOL retryable) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (finished) return;
            finished = YES;
            @synchronized(inFlight) {
                [inFlight removeObject:itemID];
            }
            if (completion) completion(didRepost, retryable);
        });
    };

    TTKUpvoteDataControllerPublishModel *publishModel = nil;
    BOOL usePublisher = NO;
    TTKRepostPublisher *publisher = nil;
    TTKUpvoteDataController *dc = nil;

    Class pubCls = objc_getClass("TTKRepostPublisher");
    if (pubCls && [pubCls respondsToSelector:@selector(shared)]) {
        @try {
            TTKRepostPublisher *pub = [pubCls shared];
            if ([pub respondsToSelector:@selector(publishModelWithAwemeModel:)] &&
                [pub respondsToSelector:@selector(publishWithModel:)]) {
                id pm = [pub publishModelWithAwemeModel:aweme];
                if (pm) {
                    publishModel = (TTKUpvoteDataControllerPublishModel *)pm;
                    publisher = pub;
                    usePublisher = YES;
                }
            }
        } @catch (NSException *ex) {
            os_log_error(OS_LOG_DEFAULT, "KyoTok auto-repost build publisher model failed: %{public}@", ex.reason ?: @"?");
        }
    }

    if (!publishModel) {
        Class upvoteCls = objc_getClass("TTKUpvoteDataController");
        Class pmCls = objc_getClass("TTKUpvoteDataControllerPublishModel");
        if (upvoteCls && pmCls && [upvoteCls respondsToSelector:@selector(dataControllerWithAwemeId:)]) {
            @try {
                dc = [upvoteCls dataControllerWithAwemeId:itemID];
                if (dc) {
                    if (([dc respondsToSelector:@selector(haveMyUpvote)] && [dc haveMyUpvote]) ||
                        ([dc respondsToSelector:@selector(haveMyVideoRepost)] && [dc haveMyVideoRepost])) {
                        KyoTokMarkAutoRepostedID(itemID);
                        finish(NO, NO);
                        return;
                    }
                    if ([dc respondsToSelector:@selector(createMyUpvote)] &&
                        [dc respondsToSelector:@selector(publishUpvoteWithModel:)]) {
                        id upvote = [dc createMyUpvote];
                        TTKUpvoteDataControllerPublishModel *pm = [[pmCls alloc] init];
                        if (upvote && pm) {
                            if ([pm respondsToSelector:@selector(setUpvote:)]) [pm setUpvote:upvote];
                            if ([pm respondsToSelector:@selector(setAwemeModel:)]) [pm setAwemeModel:aweme];
                            if ([pm respondsToSelector:@selector(setUpvoteType:)]) [pm setUpvoteType:0];
                            publishModel = pm;
                        }
                    }
                }
            } @catch (NSException *ex) {
                os_log_error(OS_LOG_DEFAULT, "KyoTok auto-repost build DC model failed: %{public}@", ex.reason ?: @"?");
            }
        }
    }

    if (!publishModel) {
        finish(NO, YES);
        return;
    }

    // Re-check controller cache right after publishModel creation (never unrepost or double-post).
    if (KyoTokAwemeAlreadyRepostedByMe(aweme, itemID)) {
        finish(NO, NO);
        return;
    }

    @try {
        if ([publishModel respondsToSelector:@selector(setNotShowToast:)]) {
            [publishModel setNotShowToast:YES];
        }
        void (^existingCompletion)(NSError *) =
            [publishModel respondsToSelector:@selector(completion)] ? [publishModel completion] : nil;
        if ([publishModel respondsToSelector:@selector(setCompletion:)]) {
            [publishModel setCompletion:^(NSError *error) {
                if (existingCompletion) existingCompletion(error);
                if (!error) {
                    KyoTokMarkAutoRepostedID(itemID);
                    dispatch_async(dispatch_get_main_queue(), ^{
                        @try {
                            TTKUpvoteInfo *info = [aweme respondsToSelector:@selector(upvoteInfo)] ? [aweme upvoteInfo] : nil;
                            if (info && [info respondsToSelector:@selector(setUserUpvoted:)]) {
                                [info setUserUpvoted:YES];
                            }
                        } @catch (__unused NSException *ex) {}
                    });
                    os_log(OS_LOG_DEFAULT, "KyoTok auto-repost %{public}@ succeeded", itemID);
                    finish(YES, NO);
                } else if (error.code == 2721) {
                    // TikTok 48.3.0: already reposted.
                    KyoTokMarkAutoRepostedID(itemID);
                    os_log(OS_LOG_DEFAULT, "KyoTok auto-repost %{public}@ already exists (2721)", itemID);
                    finish(NO, NO);
                } else {
                    BOOL permanent = (error.code == 2150 || error.code == 3017017);
                    os_log_error(OS_LOG_DEFAULT, "KyoTok auto-repost %{public}@ failed code=%ld err=%{public}@",
                                 itemID, (long)error.code, error.localizedDescription ?: @"?");
                    finish(NO, !permanent);
                }
            }];
        }

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(15.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            finish(NO, YES);
        });

        KyoTokBypassRepostConfirm = YES;
        @try {
            if (usePublisher && publisher) {
                os_log(OS_LOG_DEFAULT, "KyoTok auto-repost sending via TTKRepostPublisher %{public}@", itemID);
                [publisher publishWithModel:publishModel];
            } else if (dc) {
                os_log(OS_LOG_DEFAULT, "KyoTok auto-repost sending via TTKUpvoteDataController %{public}@", itemID);
                [dc publishUpvoteWithModel:publishModel];
            } else {
                finish(NO, NO);
            }
        } @finally {
            KyoTokBypassRepostConfirm = NO;
        }
    } @catch (NSException *ex) {
        os_log_error(OS_LOG_DEFAULT, "KyoTok auto-repost publish exception: %{public}@", ex.reason ?: @"?");
        finish(NO, NO);
    }
}

static void KyoTokRunOwnVideosBatch(NSArray<AWEAwemeModel *> *items,
                                    NSUInteger index,
                                    NSUInteger likedCount,
                                    NSUInteger repostedCount,
                                    BOOL doLike,
                                    BOOL doRepost,
                                    BOOL manual) {
    if (index >= items.count) {
        KyoTokOwnBatchBusy = NO;
        if (likedCount > 0 && repostedCount > 0) {
            [KyoTokGlassPanel showToast:[NSString stringWithFormat:KyoTokL(@"Автолайк (%lu) и репост (%lu)", @"Auto-liked (%lu) & reposted (%lu)"),
                                         (unsigned long)likedCount, (unsigned long)repostedCount]];
        } else if (likedCount > 0) {
            [KyoTokGlassPanel showToast:[NSString stringWithFormat:KyoTokL(@"Автолайк: %lu видео", @"Auto-liked %lu videos"), (unsigned long)likedCount]];
        } else if (repostedCount > 0) {
            [KyoTokGlassPanel showToast:[NSString stringWithFormat:KyoTokL(@"Авторепост: %lu видео", @"Auto-reposted %lu videos"), (unsigned long)repostedCount]];
        } else if (manual) {
            [KyoTokGlassPanel showToast:KyoTokL(@"Все загруженные видео уже обработаны", @"All loaded videos already processed")];
        }
        if (KyoTokOwnBatchNeedsResweep) {
            KyoTokOwnBatchNeedsResweep = NO;
            KyoTokProcessOwnVideosNow(NO);
        }
        return;
    }

    AWEAwemeModel *aweme = items[index];
    NSString *itemID = nil;
    BOOL eligibleLike = doLike && KyoTokIsEligibleOwnAweme(aweme, NO, &itemID) &&
                        !KyoTokAwemeAlreadyLikedByMe(aweme, itemID);
    BOOL eligibleRepost = doRepost && KyoTokIsEligibleOwnAweme(aweme, YES, &itemID) &&
                          !KyoTokAwemeAlreadyRepostedByMe(aweme, itemID);

    if (!eligibleLike && !eligibleRepost) {
        KyoTokRunOwnVideosBatch(items, index + 1, likedCount, repostedCount, doLike, doRepost, manual);
        return;
    }

    void (^advance)(BOOL, BOOL) = ^(BOOL didLike, BOOL didRepost) {
        NSUInteger nextLiked = likedCount + (didLike ? 1 : 0);
        NSUInteger nextReposted = repostedCount + (didRepost ? 1 : 0);
        if (index + 1 >= items.count) {
            KyoTokRunOwnVideosBatch(items, index + 1, nextLiked, nextReposted, doLike, doRepost, manual);
            return;
        }
        double delay = (didLike || didRepost) ? 0.65 : 0.15;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            KyoTokRunOwnVideosBatch(items, index + 1, nextLiked, nextReposted, doLike, doRepost, manual);
        });
    };

    if (eligibleLike && eligibleRepost) {
        KyoTokPerformAutoLike(aweme, itemID, ^(BOOL didLike, BOOL retryableLike) {
            KyoTokPerformAutoRepost(aweme, itemID, ^(BOOL didRepost, BOOL retryableRepost) {
                advance(didLike, didRepost);
            });
        });
    } else if (eligibleLike) {
        KyoTokPerformAutoLike(aweme, itemID, ^(BOOL didLike, BOOL retryableLike) {
            advance(didLike, NO);
        });
    } else {
        KyoTokPerformAutoRepost(aweme, itemID, ^(BOOL didRepost, BOOL retryableRepost) {
            advance(NO, didRepost);
        });
    }
}

void KyoTokProcessOwnVideosNow(BOOL manual) {
    dispatch_async(dispatch_get_main_queue(), ^{
        BOOL doLike = [KyoTokSettings boolForKey:@"auto_like_own"];
        BOOL doRepost = [KyoTokSettings boolForKey:@"auto_repost_own"];
        if (!doLike && !doRepost) return;
        if (KyoTokOwnBatchBusy) {
            KyoTokOwnBatchNeedsResweep = YES;
            return;
        }

        NSMutableArray<AWEAwemeModel *> *targets = [NSMutableArray array];
        NSMutableSet<NSString *> *seen = [NSMutableSet set];
        BOOL hasAnyLoadedOwnPost = NO;

        for (id dm in KyoTokWeakAll(KyoTokOwnPostsDataManagers())) {
            @try {
                if ([dm respondsToSelector:@selector(isCurrentUser)] && ![(AWEUserPostsDataManager *)dm isCurrentUser]) {
                    continue;
                }
                NSArray *lists[3] = {
                    [dm respondsToSelector:@selector(dataSource)] ? [(AWEUserPostsDataManager *)dm dataSource] : nil,
                    [dm respondsToSelector:@selector(normalDataSource)] ? [(AWEUserPostsDataManager *)dm normalDataSource] : nil,
                    [dm respondsToSelector:@selector(originDataSource)] ? [(AWEUserPostsDataManager *)dm originDataSource] : nil,
                };
                for (int i = 0; i < 3; i++) {
                    if (![lists[i] isKindOfClass:[NSArray class]]) continue;
                    for (id obj in lists[i]) {
                        NSString *itemID = nil;
                        if (!KyoTokIsEligibleOwnAweme(obj, NO, &itemID)) continue;
                        hasAnyLoadedOwnPost = YES;
                        if ([seen containsObject:itemID]) continue;
                        AWEAwemeModel *aweme = (AWEAwemeModel *)obj;
                        BOOL needLike = doLike && !KyoTokAwemeAlreadyLikedByMe(aweme, itemID);
                        BOOL needRepost = doRepost && KyoTokIsEligibleOwnAweme(aweme, YES, NULL) &&
                                          !KyoTokAwemeAlreadyRepostedByMe(aweme, itemID);
                        if (needLike || needRepost) {
                            [seen addObject:itemID];
                            [targets addObject:aweme];
                        }
                    }
                }
            } @catch (__unused NSException *ex) {}
        }

        os_log(OS_LOG_DEFAULT, "KyoTok own-videos sweep targets=%lu loaded=%d (like=%d repost=%d)",
               (unsigned long)targets.count, hasAnyLoadedOwnPost, doLike, doRepost);

        if (targets.count == 0) {
            if (manual) {
                [KyoTokGlassPanel showToast:hasAnyLoadedOwnPost
                    ? KyoTokL(@"Все загруженные видео уже обработаны", @"All loaded videos already processed")
                    : KyoTokL(@"Открой свой профиль для загрузки видео", @"Open your profile to load videos")];
            }
            return;
        }

        KyoTokOwnBatchBusy = YES;
        KyoTokOwnBatchNeedsResweep = NO;
        KyoTokRunOwnVideosBatch([targets copy], 0, 0, 0, doLike, doRepost, manual);
    });
}

static void KyoTokScheduleOwnVideosSweep(void) {
    if (![KyoTokSettings boolForKey:@"auto_like_own"] && ![KyoTokSettings boolForKey:@"auto_repost_own"]) return;
    NSUInteger gen = ++KyoTokOwnSweepGen;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (gen != KyoTokOwnSweepGen) return;
        KyoTokProcessOwnVideosNow(NO);
    });
}

static void KyoTokRunPublishedAwemeAttempt(AWEAwemeModel *aweme,
                                           NSString *itemID,
                                           NSUInteger attempt,
                                           BOOL hadLikeSuccess,
                                           BOOL hadRepostSuccess) {
    BOOL doLike = [KyoTokSettings boolForKey:@"auto_like_own"] &&
                  !hadLikeSuccess &&
                  !KyoTokAwemeAlreadyLikedByMe(aweme, itemID);
    BOOL doRepost = [KyoTokSettings boolForKey:@"auto_repost_own"] &&
                    !hadRepostSuccess &&
                    KyoTokIsEligibleOwnAweme(aweme, YES, NULL) &&
                    !KyoTokAwemeAlreadyRepostedByMe(aweme, itemID);

    if (!doLike && !doRepost) {
        NSMutableSet<NSString *> *pipeline = KyoTokPublishPipelineIDs();
        @synchronized(pipeline) {
            [pipeline removeObject:itemID];
        }
        if (hadLikeSuccess && hadRepostSuccess) {
            [KyoTokGlassPanel showToast:KyoTokL(@"Автолайк и авторепост выполнены", @"Auto-like & auto-repost done")];
        } else if (hadLikeSuccess) {
            [KyoTokGlassPanel showToast:KyoTokL(@"Автолайк поставлен", @"Auto-liked")];
        } else if (hadRepostSuccess) {
            [KyoTokGlassPanel showToast:KyoTokL(@"Авторепост опубликован", @"Auto-repost published")];
        }
        return;
    }

    void (^onStepDone)(BOOL, BOOL, BOOL, BOOL) = ^(BOOL didLike, BOOL retryLike, BOOL didRepost, BOOL retryRepost) {
        BOOL totalLike = hadLikeSuccess || didLike;
        BOOL totalRepost = hadRepostSuccess || didRepost;
        BOOL shouldRetry = (attempt < 2) && (retryLike || retryRepost);
        if (shouldRetry) {
            double backoff = (attempt == 0) ? 3.0 : 6.0;
            os_log(OS_LOG_DEFAULT, "KyoTok publish %{public}@ retry #%lu in %.1fs (like=%d/%d repost=%d/%d)",
                   itemID, (unsigned long)(attempt + 1), backoff, totalLike, retryLike, totalRepost, retryRepost);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(backoff * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                KyoTokRunPublishedAwemeAttempt(aweme, itemID, attempt + 1, totalLike, totalRepost);
            });
            return;
        }
        NSMutableSet<NSString *> *pipeline = KyoTokPublishPipelineIDs();
        @synchronized(pipeline) {
            [pipeline removeObject:itemID];
        }
        if (totalLike && totalRepost) {
            [KyoTokGlassPanel showToast:KyoTokL(@"Автолайк и авторепост выполнены", @"Auto-like & auto-repost done")];
        } else if (totalLike) {
            [KyoTokGlassPanel showToast:KyoTokL(@"Автолайк поставлен", @"Auto-liked")];
        } else if (totalRepost) {
            [KyoTokGlassPanel showToast:KyoTokL(@"Авторепост опубликован", @"Auto-repost published")];
        }
    };

    if (doLike && doRepost) {
        KyoTokPerformAutoLike(aweme, itemID, ^(BOOL didLike, BOOL retryLike) {
            KyoTokPerformAutoRepost(aweme, itemID, ^(BOOL didRepost, BOOL retryRepost) {
                onStepDone(didLike, retryLike, didRepost, retryRepost);
            });
        });
    } else if (doLike) {
        KyoTokPerformAutoLike(aweme, itemID, ^(BOOL didLike, BOOL retryLike) {
            onStepDone(didLike, retryLike, NO, NO);
        });
    } else {
        KyoTokPerformAutoRepost(aweme, itemID, ^(BOOL didRepost, BOOL retryRepost) {
            onStepDone(NO, NO, didRepost, retryRepost);
        });
    }
}

static void KyoTokHandleOwnPublishedAweme(AWEAwemeModel *aweme, const char *sourceTag) {
    NSString *itemID = nil;
    if (!KyoTokIsEligibleOwnAweme(aweme, NO, &itemID)) return;
    BOOL doLike = [KyoTokSettings boolForKey:@"auto_like_own"];
    BOOL doRepost = [KyoTokSettings boolForKey:@"auto_repost_own"];
    if (!doLike && !doRepost) return;

    NSMutableSet<NSString *> *pipeline = KyoTokPublishPipelineIDs();
    @synchronized(pipeline) {
        if ([pipeline containsObject:itemID]) return;
        if (pipeline.count > 200) [pipeline removeAllObjects];
        [pipeline addObject:itemID];
    }

    os_log(OS_LOG_DEFAULT, "KyoTok publish detected via %{public}s itemID=%{public}@", sourceTag, itemID);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        KyoTokRunPublishedAwemeAttempt(aweme, itemID, 0, NO, NO);
    });
}

static void KyoTokRegisterOwnPostsManager(id dm) {
    if (!dm) return;
    if ([dm respondsToSelector:@selector(isCurrentUser)] && ![(AWEUserPostsDataManager *)dm isCurrentUser]) {
        return;
    }
    KyoTokWeakAdd(KyoTokOwnPostsDataManagers(), dm);
    KyoTokScheduleOwnVideosSweep();
}

%group OwnPostsHooks

%hook AWEUserPostsDataManager

- (void)setDataSource:(id)dataSource {
    %orig(dataSource);
    KyoTokRegisterOwnPostsManager(self);
}

- (void)setNormalDataSource:(id)dataSource {
    %orig(dataSource);
    KyoTokRegisterOwnPostsManager(self);
}

- (void)dataSourceAddNewPosts:(id)posts {
    %orig(posts);
    KyoTokRegisterOwnPostsManager(self);
}

- (void)addNewPosts:(id)posts toDataSource:(id)dataSource {
    %orig(posts, dataSource);
    KyoTokRegisterOwnPostsManager(self);
}

- (void)p_postworkSortingWithRsp:(id)rsp {
    %orig(rsp);
    KyoTokRegisterOwnPostsManager(self);
}

- (void)p_loadCachedPostWorksIfNeed {
    %orig;
    KyoTokRegisterOwnPostsManager(self);
}

- (void)flowChunkRequestDidReceiveDictionary:(id)dict cost:(double)cost {
    %orig(dict, cost);
    KyoTokRegisterOwnPostsManager(self);
}

%end

%end

%group ProfilePublishHooks

%hook TTKProfileHomeViewController

- (void)publishSession:(id)session didFinishCreateAweme:(id)aweme {
    %orig(session, aweme);
    if (aweme) KyoTokHandleOwnPublishedAweme((AWEAwemeModel *)aweme, "TTKProfileHomeVC.didFinishCreateAweme");
}

- (void)didPostAweme:(id)notification {
    %orig(notification);
    @try {
        id aweme = nil;
        if ([notification isKindOfClass:[NSNotification class]]) {
            NSDictionary *info = [(NSNotification *)notification userInfo];
            for (id val in info.allValues) {
                if ([val respondsToSelector:@selector(itemID)]) {
                    aweme = val;
                    break;
                }
            }
            if (!aweme && [[(NSNotification *)notification object] respondsToSelector:@selector(itemID)]) {
                aweme = [(NSNotification *)notification object];
            }
        } else if ([notification respondsToSelector:@selector(itemID)]) {
            aweme = notification;
        }
        if (aweme) KyoTokHandleOwnPublishedAweme((AWEAwemeModel *)aweme, "TTKProfileHomeVC.didPostAweme");
    } @catch (__unused NSException *ex) {}
}

%end

%end

%group PublishFinishedHooks

%hook AWEPublishFinishedStage

- (void)executeTask {
    AWEAwemeModel *aweme = nil;
    @try {
        if ([self respondsToSelector:@selector(createAwemeResponse)]) {
            AWECreateAwemeResponse *resp = [self createAwemeResponse];
            if ([resp respondsToSelector:@selector(aweme)]) aweme = [resp aweme];
        }
    } @catch (__unused NSException *ex) {}
    %orig;
    if (aweme) KyoTokHandleOwnPublishedAweme(aweme, "AWEPublishFinishedStage");
}

%end

%end

%group PublishFinalHooks

%hook AWEPublishFinalStage

- (void)executeTask {
    AWEAwemeModel *aweme = nil;
    @try {
        if ([self respondsToSelector:@selector(createAwemeResponse)]) {
            AWECreateAwemeResponse *resp = [self createAwemeResponse];
            if ([resp respondsToSelector:@selector(aweme)]) aweme = [resp aweme];
        }
    } @catch (__unused NSException *ex) {}
    %orig;
    if (aweme) KyoTokHandleOwnPublishedAweme(aweme, "AWEPublishFinalStage");
}

%end

%end

%group PublishServiceHooks

%hook AWEPublishService

- (void)task:(id)task didEndWithResult:(NSInteger)result error:(NSError *)error {
    %orig(task, result, error);
    // AWEPublishResultSuccess == 0 in TikTok 48.3.0.
    if (result != 0 || error || !task) return;
    AWEAwemeModel *aweme = nil;
    @try {
        if ([task respondsToSelector:@selector(aweme)]) aweme = [(AWEPublishBaseTask *)task aweme];
    } @catch (__unused NSException *ex) {}
    if (aweme) KyoTokHandleOwnPublishedAweme(aweme, "AWEPublishService.didEnd");
}

- (void)task:(id)task didWholeEndWithResult:(NSInteger)result error:(NSError *)error {
    %orig(task, result, error);
    if (result != 0 || error || !task) return;
    AWEAwemeModel *aweme = nil;
    @try {
        if ([task respondsToSelector:@selector(aweme)]) aweme = [(AWEPublishBaseTask *)task aweme];
    } @catch (__unused NSException *ex) {}
    if (aweme) KyoTokHandleOwnPublishedAweme(aweme, "AWEPublishService.didWholeEnd");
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

    Class streakInfoCls = objc_getClass("_TtC17TikTokIMImplSwift26InboxCellStreakInfoService");
    if (streakInfoCls) {
        %init(StreakInfoHooks, KyoTokInboxCellStreakInfoService = streakInfoCls);
    }
    Class favMgrCls = objc_getClass("_TtC15TikTokIMSticker28IMStickerFavoriteDataManager");
    if (favMgrCls) {
        %init(FavStickerHooks, KyoTokIMStickerFavoriteDataManager = favMgrCls);
    }
    Class recentProvCls = objc_getClass("_TtC17TikTokIMImplSwift32StickersRecentSentProviderIMImpl");
    if (recentProvCls) {
        %init(RecentStickerHooks, KyoTokRecentSentStickerProvider = recentProvCls);
    }
    Class msgListVCCls = objc_getClass("AWEIMMessageListViewController");
    if (msgListVCCls) {
        %init(MsgListVCHooks, KyoTokIMMessageListVC = msgListVCCls);
    }
    if (objc_getClass("TIMOConversation")) {
        %init(ConvRegistryHooks);
    }
    if (objc_getClass("AWEUserPostsDataManager")) {
        %init(OwnPostsHooks);
    }
    if (objc_getClass("TTKProfileHomeViewController")) {
        %init(ProfilePublishHooks);
    }
    if (objc_getClass("AWEPublishFinishedStage")) {
        %init(PublishFinishedHooks);
    }
    if (objc_getClass("AWEPublishFinalStage")) {
        %init(PublishFinalHooks);
    }
    if (objc_getClass("AWEPublishService")) {
        %init(PublishServiceHooks);
    }
}
