%config(generator=internal);
#import "KyoTokHooksPrivate.h"

static const NSUInteger KyoTokDMCacheLimit = 500;
static const void *KyoTokDeletedBadgeKey = &KyoTokDeletedBadgeKey;

@interface KyoTokDMCache : NSObject
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSDictionary *> *entries;
@property (nonatomic, strong) dispatch_queue_t ioQueue;
@property (nonatomic, strong) NSURL *file;
@property (nonatomic) BOOL writeScheduled;
+ (instancetype)shared;
- (void)rememberText:(NSString *)text key:(NSString *)key;
- (BOOL)markDeleted:(NSString *)key;
- (NSString *)deletedText:(NSString *)key;
- (NSArray<NSDictionary *> *)deletedMessagesForAccount:(NSString *)account;
- (void)clear;
@end

@implementation KyoTokDMCache

+ (instancetype)shared {
    static KyoTokDMCache *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [KyoTokDMCache new]; });
    return cache;
}

- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    _ioQueue = dispatch_queue_create("app.kyotok.dm-cache", DISPATCH_QUEUE_SERIAL);
    NSURL *base = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    _file = [[base URLByAppendingPathComponent:@"KyoTok" isDirectory:YES] URLByAppendingPathComponent:@"dm_cache.plist"];
    _entries = [NSMutableDictionary dictionary];
    NSDictionary *stored = _file ? [NSDictionary dictionaryWithContentsOfURL:_file] : nil;
    [stored enumerateKeysAndObjectsUsingBlock:^(id key, id value, BOOL *stop) {
        if ([key isKindOfClass:NSString.class] && [value isKindOfClass:NSDictionary.class] &&
            [value[@"text"] isKindOfClass:NSString.class] && [value[@"deleted"] isKindOfClass:NSNumber.class] &&
            [value[@"updated"] isKindOfClass:NSDate.class]) {
            self->_entries[key] = value;
        }
        *stop = self->_entries.count >= KyoTokDMCacheLimit;
    }];
    return self;
}

// The caller holds the cache monitor. The serial queue preserves disk write and purge ordering.
- (void)scheduleWrite {
    if (self.writeScheduled || !self.file) return;
    self.writeScheduled = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 3), self.ioQueue, ^{
        NSDictionary *snapshot;
        @synchronized(self) {
            self.writeScheduled = NO;
            snapshot = [self.entries copy];
        }
        if (!snapshot.count) {
            [NSFileManager.defaultManager removeItemAtURL:self.file error:NULL];
            return;
        }
        NSURL *directory = [self.file URLByDeletingLastPathComponent];
        [NSFileManager.defaultManager createDirectoryAtURL:directory withIntermediateDirectories:YES attributes:nil error:NULL];
        NSData *data = [NSPropertyListSerialization dataWithPropertyList:snapshot
                                                                   format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];
        if ([data writeToURL:self.file options:NSDataWritingAtomic | NSDataWritingFileProtectionComplete error:NULL]) {
            [self.file setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:NULL];
        }
    });
}

- (void)rememberText:(NSString *)text key:(NSString *)key {
    if (!key.length || ![text isKindOfClass:NSString.class] || !text.length) return;
    if (text.length > 4096) {
        NSUInteger end = [text rangeOfComposedCharacterSequenceAtIndex:4095].location;
        text = [text substringToIndex:end];
    }
    @synchronized(self) {
        NSDictionary *current = self.entries[key];
        if ([current[@"deleted"] boolValue] || [text isEqualToString:current[@"text"]]) return;
        if (!current && self.entries.count >= KyoTokDMCacheLimit) {
            NSString *oldest = [self.entries keysSortedByValueUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
                BOOL aDeleted = [a[@"deleted"] boolValue], bDeleted = [b[@"deleted"] boolValue];
                if (aDeleted != bDeleted) return aDeleted ? NSOrderedDescending : NSOrderedAscending;
                return [a[@"updated"] compare:b[@"updated"]];
            }].firstObject;
            if (oldest) [self.entries removeObjectForKey:oldest];
        }
        self.entries[key] = @{ @"text": [text copy], @"deleted": @NO, @"updated": NSDate.date };
        [self scheduleWrite];
    }
}

- (BOOL)markDeleted:(NSString *)key {
    if (!key.length) return NO;
    @synchronized(self) {
        NSDictionary *current = self.entries[key];
        if (!current) return NO;
        if (![current[@"deleted"] boolValue]) {
            self.entries[key] = @{ @"text": current[@"text"], @"deleted": @YES, @"updated": NSDate.date };
            [self scheduleWrite];
        }
        return YES;
    }
}

- (NSString *)deletedText:(NSString *)key {
    if (!key.length) return nil;
    @synchronized(self) {
        NSDictionary *entry = self.entries[key];
        return [entry[@"deleted"] boolValue] ? entry[@"text"] : nil;
    }
}

- (NSArray<NSDictionary *> *)deletedMessagesForAccount:(NSString *)account {
    if (!account.length) return @[];
    NSString *prefix = [account stringByAppendingString:@":"];
    NSMutableArray *result = [NSMutableArray array];
    @synchronized(self) {
        [self.entries enumerateKeysAndObjectsUsingBlock:^(NSString *key, NSDictionary *entry, __unused BOOL *stop) {
            if ([key hasPrefix:prefix] && [entry[@"deleted"] boolValue]) [result addObject:entry];
        }];
    }
    [result sortUsingComparator:^NSComparisonResult(NSDictionary *first, NSDictionary *second) {
        return [second[@"updated"] compare:first[@"updated"]];
    }];
    return [result copy];
}

- (void)clear {
    @synchronized(self) {
        [self.entries removeAllObjects];
        if (!self.file) return;
        dispatch_async(self.ioQueue, ^{ [NSFileManager.defaultManager removeItemAtURL:self.file error:NULL]; });
    }
}

@end

static NSString *KyoTokDecimalID(id value) {
    NSString *string = [value isKindOfClass:NSNumber.class] ? [value stringValue] : value;
    if (![string isKindOfClass:NSString.class] || !string.length || string.length > 24) return nil;
    NSCharacterSet *digits = [NSCharacterSet characterSetWithCharactersInString:@"0123456789"];
    if ([string rangeOfCharacterFromSet:digits.invertedSet].location != NSNotFound || [string hasPrefix:@"0"]) return nil;
    return string;
}

static NSString *KyoTokDMAccount(void) {
    AWEUserService *service = [%c(AWEUserService) sharedService];
    return KyoTokDecimalID([[service currentLoginUser] userID]);
}

static NSString *KyoTokDMKey(NSString *account, id serverID) {
    NSString *identifier = KyoTokDecimalID(serverID);
    return account.length && identifier.length ? [NSString stringWithFormat:@"%@:%@", account, identifier] : nil;
}

static NSString *KyoTokIncomingMessageKey(AWEIMMessage *message) {
    if (![message isKindOfClass:%c(AWEIMTextMessage)] || [message sendFromMe]) return nil;
    return KyoTokDMKey(KyoTokDMAccount(), @([message serverMessageID]));
}

static void KyoTokRememberIncomingMessages(id messages) {
    if (![KyoTokSettings boolForKey:@"anti_revoke_dm"] || ![messages isKindOfClass:NSArray.class]) return;
    NSString *account = KyoTokDMAccount();
    if (!account.length) return;
    KyoTokDMCache *cache = [KyoTokDMCache shared];
    BOOL archived = NO;
    for (TIMOMessage *message in messages) {
        if (![message isKindOfClass:%c(TIMOMessage)] ||
            [account isEqualToString:[@([message sender]) stringValue]] || [message sender] <= 0) continue;
        NSString *key = KyoTokDMKey(account, [message serverMessageID]);
        if (!key) continue;
        if ([message recalled]) {
            NSString *actor = KyoTokDecimalID([message recallUID]);
            if (actor.length && ![actor isEqualToString:account] && [cache markDeleted:key]) archived = YES;
            continue;
        }
        id content = [message content];
        if ([content isKindOfClass:NSString.class] && [content length] <= 65536 && [content hasPrefix:@"{"]) {
            NSData *json = [content dataUsingEncoding:NSUTF8StringEncoding];
            content = json ? [NSJSONSerialization JSONObjectWithData:json options:0 error:NULL] : nil;
        }
        if ([content isKindOfClass:NSDictionary.class]) {
            [cache rememberText:content[@"text"] key:key];
        }
    }
    if (archived) KyoTokRefreshAntiRevokeBadges();
}

static void KyoTokUpdateDeletedBadge(AWEIMUserMessageCellView *cell) {
    if (!NSThread.isMainThread) return;
    UILabel *badge = objc_getAssociatedObject(cell, KyoTokDeletedBadgeKey);
    badge.hidden = YES;
    if (!cell.window || ![KyoTokSettings boolForKey:@"anti_revoke_dm"]) return;
    id model = [cell userCellViewModel];
    if (![model respondsToSelector:@selector(getUnderlyingMessage)]) return;
    AWEIMMessage *message = [model getUnderlyingMessage];
    NSString *key = KyoTokIncomingMessageKey(message);
    if (![[KyoTokDMCache shared] deletedText:key].length) return;
    UIView *bubble = [cell mainBubbleView];
    if (!bubble.superview || bubble.hidden || CGRectIsEmpty(bubble.bounds)) return;

    if (!badge) {
        badge = [[UILabel alloc] initWithFrame:CGRectZero];
        badge.font = [UIFont systemFontOfSize:10 weight:UIFontWeightSemibold];
        badge.textAlignment = NSTextAlignmentCenter;
        badge.textColor = UIColor.systemRedColor;
        badge.backgroundColor = UIColor.secondarySystemBackgroundColor;
        badge.layer.cornerRadius = 6;
        badge.clipsToBounds = YES;
        [cell addSubview:badge];
        objc_setAssociatedObject(cell, KyoTokDeletedBadgeKey, badge, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    badge.text = KyoTokTr(@"удалено");
    CGRect bubbleFrame = [cell convertRect:bubble.bounds fromView:bubble];
    CGFloat width = ceil(badge.intrinsicContentSize.width) + 10;
    CGFloat x = CGRectGetMaxX(bubbleFrame) + 4;
    x = MAX(0, MIN(x, CGRectGetWidth(cell.bounds) - width));
    badge.frame = CGRectMake(x, CGRectGetMinY(bubbleFrame), width, 15);
    badge.hidden = NO;
    [cell bringSubviewToFront:badge];
}

void KyoTokRefreshAntiRevokeBadges(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        for (AWEIMUserMessageCellView *cell in KyoTokWeakAll(KyoTokActiveChatCells())) {
            KyoTokUpdateDeletedBadge(cell);
        }
    });
}

void KyoTokClearAntiRevokeCache(void) {
    [[KyoTokDMCache shared] clear];
    KyoTokRefreshAntiRevokeBadges();
}

@interface KyoTokSavedDMViewController : UITableViewController
@property (nonatomic, copy) NSArray<NSDictionary *> *messages;
@property (nonatomic, strong) NSDateFormatter *dateFormatter;
@end

@implementation KyoTokSavedDMViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = KyoTokTr(@"Сохранённые ЛС");
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                                                           target:self action:@selector(closeArchive)];
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"SavedDM"];
    self.tableView.allowsSelection = NO;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.dateFormatter = [NSDateFormatter new];
    self.dateFormatter.locale = [[NSLocale alloc] initWithLocaleIdentifier:[KyoTokSettings languageCode]];
    self.dateFormatter.dateStyle = NSDateFormatterMediumStyle;
    self.dateFormatter.timeStyle = NSDateFormatterShortStyle;
}

- (void)closeArchive {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.messages.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"SavedDM" forIndexPath:indexPath];
    NSDictionary *message = self.messages[(NSUInteger)indexPath.row];
    UIListContentConfiguration *content = [cell defaultContentConfiguration];
    content.text = message[@"text"];
    content.textProperties.numberOfLines = 0;
    content.secondaryText = [NSString stringWithFormat:@"%@ · %@", KyoTokTr(@"удалено"),
                             [self.dateFormatter stringFromDate:message[@"updated"]]];
    content.secondaryTextProperties.color = UIColor.secondaryLabelColor;
    cell.contentConfiguration = content;
    return cell;
}

@end

void KyoTokPresentSavedDMs(UIViewController *presenter) {
    if (!presenter || presenter.presentedViewController) return;
    NSArray *messages = [[KyoTokDMCache shared] deletedMessagesForAccount:KyoTokDMAccount()];
    if (!messages.count) {
        [KyoTokGlassPanel showToast:KyoTokTr(@"Сохранённых удалённых сообщений пока нет")];
        return;
    }
    KyoTokSavedDMViewController *archive = [[KyoTokSavedDMViewController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    archive.messages = messages;
    UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:archive];
    [presenter presentViewController:navigation animated:YES completion:nil];
}

%group AntiRevokeHooks

%hook TIMOMessage

- (void)onMessagesCreated:(id)messages belongingConversationMap:(id)map reason:(id)reason isPullMessage:(BOOL)pull {
    KyoTokRememberIncomingMessages(messages);
    %orig(messages, map, reason, pull);
}

- (void)onMessagesUpdated:(id)messages belongingConversationMap:(id)map reason:(id)reason {
    KyoTokRememberIncomingMessages(messages);
    %orig(messages, map, reason);
}

- (void)onMessagesDeleted:(id)messages belongingConversationMap:(id)map {
    if ([KyoTokSettings boolForKey:@"anti_revoke_dm"] && [messages isKindOfClass:NSArray.class]) {
        NSString *account = KyoTokDMAccount();
        BOOL changed = NO;
        for (TIMOMessage *message in messages) {
            if (![message isKindOfClass:%c(TIMOMessage)] || ![message recalled]) continue;
            NSString *actor = KyoTokDecimalID([message recallUID]);
            if (!actor.length || [actor isEqualToString:account]) continue;
            if ([[KyoTokDMCache shared] markDeleted:KyoTokDMKey(account, [message serverMessageID])]) changed = YES;
        }
        if (changed) KyoTokRefreshAntiRevokeBadges();
    }
    %orig(messages, map);
}

%end

%hook TIMCommandActorRecallMessage

- (void)performRecallMessageWithServerMessageID:(long long)serverID recallUID:(id)recallUID context:(id)context {
    if ([KyoTokSettings boolForKey:@"anti_revoke_dm"]) {
        NSString *account = KyoTokDMAccount();
        NSString *actor = KyoTokDecimalID(recallUID);
        NSString *key = KyoTokDMKey(account, @(serverID));
        if (actor.length && ![actor isEqualToString:account] && [[KyoTokDMCache shared] markDeleted:key]) {
            KyoTokRefreshAntiRevokeBadges();
            return;
        }
    }
    %orig(serverID, recallUID, context);
}

%end

%hook AWEIMMessage

- (BOOL)recalled {
    BOOL recalled = %orig;
    if (!recalled || ![KyoTokSettings boolForKey:@"anti_revoke_dm"]) return recalled;
    NSString *actor = KyoTokDecimalID([self recallUID]);
    NSString *account = KyoTokDMAccount();
    if (!actor.length || [actor isEqualToString:account]) return recalled;
    return ![[KyoTokDMCache shared] markDeleted:KyoTokIncomingMessageKey(self)];
}

%end

%hook AWEIMTextMessage

- (NSString *)text {
    NSString *text = %orig;
    if (![KyoTokSettings boolForKey:@"anti_revoke_dm"]) return text;
    NSString *key = KyoTokIncomingMessageKey(self);
    if (!key) return text;
    KyoTokDMCache *cache = [KyoTokDMCache shared];
    NSString *deleted = [cache deletedText:key];
    if (deleted.length) return deleted;
    if (![self recalled]) [cache rememberText:text key:key];
    return [cache deletedText:key] ?: text;
}

%end

%hook AWEIMTextMessageCellViewModel

- (NSString *)displayTextContent {
    NSString *text = %orig;
    if (![KyoTokSettings boolForKey:@"anti_revoke_dm"]) return text;
    NSString *key = KyoTokIncomingMessageKey([self getUnderlyingMessage]);
    return key ? ([[KyoTokDMCache shared] deletedText:key] ?: text) : text;
}

%end

%hook AWEIMUserMessageCellView

- (void)layoutSubviews {
    %orig;
    KyoTokUpdateDeletedBadge(self);
}

- (void)prepareForReuse {
    %orig;
    UILabel *badge = objc_getAssociatedObject(self, KyoTokDeletedBadgeKey);
    badge.hidden = YES;
    badge.text = nil;
}

%end

%end

void KyoTokInitAntiRevokeHooks(void) {
    %init(AntiRevokeHooks);
}
