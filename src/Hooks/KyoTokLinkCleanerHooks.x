%config(generator=internal);
#import "KyoTokHooksPrivate.h"

static __thread BOOL KyoTokLinkCleanInProgress = NO;
static NSString *const KyoTokCopyPostURLKey = @"app.kyotok.copy-post-url";

@interface AWECopyLinkShareChannel : NSObject
- (AWEShareContext *)context;
@end

static NSSet<NSString *> *KyoTokTrackingParamNames(void) {
    static NSSet<NSString *> *params;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        params = [NSSet setWithArray:@[
            @"_r",
            @"_t",
            @"u_code",
            @"share_link_id",
            @"checksum",
            @"sec_user_id",
            @"social_share_type",
            @"share_app_id",
            @"share_item_id",
            @"share_author_id",
            @"sender_device",
            @"sender_web_id",
            @"is_from_webapp",
            @"is_copy_url",
            @"tt_from",
            @"enter_from",
            @"enter_method",
            @"source",
            @"timestamp",
            @"user_id",
            @"enable_checksum",
            @"preview_pb",
            @"sharer_language",
            @"ug_btm",
            @"ug_source",
            @"ug_campaign",
            @"ug_medium",
            @"ug_content",
            @"fbclid",
            @"gclid",
            @"igshid",
            @"si",
            @"refer",
            @"referer_video_id",
            @"referer_url",
            @"share_iid",
            @"share_cid",
            @"did",
            @"iid",
            @"language",
            @"region",
        ]];
    });
    return params;
}

static BOOL KyoTokIsTikTokShareHost(NSString *host) {
    if (![host isKindOfClass:[NSString class]] || host.length == 0) return NO;
    NSString *lower = host.lowercaseString;
    return [lower isEqualToString:@"tiktok.com"] ||
           [lower hasSuffix:@".tiktok.com"] ||
           [lower isEqualToString:@"musical.ly"] ||
           [lower hasSuffix:@".musical.ly"];
}

static BOOL KyoTokIsShortPostLink(NSURL *url) {
    NSString *host = url.host.lowercaseString;
    return [host isEqualToString:@"vm.tiktok.com"] || [host isEqualToString:@"vt.tiktok.com"] ||
        [url.path hasPrefix:@"/t/"];
}

static BOOL KyoTokIsShareLink(NSURL *url) {
    NSString *scheme = url.scheme.lowercaseString;
    if ((![scheme isEqualToString:@"https"] && ![scheme isEqualToString:@"http"]) ||
        url.user || url.password || !KyoTokIsTikTokShareHost(url.host)) return NO;
    NSString *path = url.path;
    return KyoTokIsShortPostLink(url) || [path hasPrefix:@"/@"] ||
        [path hasPrefix:@"/video/"] || [path hasPrefix:@"/photo/"] ||
        [path hasPrefix:@"/music/"] || [path hasPrefix:@"/tag/"] ||
        [path hasPrefix:@"/share/"];
}

NSURL *KyoTokCleanTikTokURL(NSURL *url) {
    if (![url isKindOfClass:[NSURL class]]) return url;
    if (!KyoTokIsShareLink(url)) return url;
    NSURL *canonical = NSThread.currentThread.threadDictionary[KyoTokCopyPostURLKey];
    if (canonical && KyoTokIsShortPostLink(url)) return canonical;

    NSURLComponents *comps = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    if (!comps || comps.queryItems.count == 0) return url;

    NSSet<NSString *> *blocked = KyoTokTrackingParamNames();
    NSMutableArray<NSURLQueryItem *> *kept = [NSMutableArray arrayWithCapacity:comps.queryItems.count];
    BOOL removedAny = NO;
    for (NSURLQueryItem *item in comps.queryItems) {
        NSString *key = item.name.lowercaseString ?: @"";
        if ([blocked containsObject:key] || [key hasPrefix:@"utm_"] || [key hasPrefix:@"share_"]) {
            removedAny = YES;
            continue;
        }
        [kept addObject:item];
    }
    if (!removedAny) return url;

    comps.queryItems = kept.count > 0 ? kept : nil;
    return comps.URL ?: url;
}

NSString *KyoTokCleanTikTokText(NSString *text) {
    if (![text isKindOfClass:[NSString class]] || text.length == 0) return text;
    if (![text.lowercaseString containsString:@"tiktok.com"] &&
        ![text.lowercaseString containsString:@"musical.ly"]) {
        return text;
    }

    // Fast path: entire string is a single URL.
    NSString *trimmed = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSURL *direct = [NSURL URLWithString:trimmed];
    if (direct && KyoTokIsTikTokShareHost(direct.host) && trimmed.length == text.length) {
        NSURL *cleaned = KyoTokCleanTikTokURL(direct);
        return cleaned.absoluteString ?: text;
    }

    static NSDataDetector *detector;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        detector = [NSDataDetector dataDetectorWithTypes:NSTextCheckingTypeLink error:NULL];
    });
    if (!detector) return text;

    NSArray<NSTextCheckingResult *> *matches =
        [detector matchesInString:text options:0 range:NSMakeRange(0, text.length)];
    if (matches.count == 0) return text;

    NSMutableString *result = [text mutableCopy];
    BOOL changed = NO;
    for (NSTextCheckingResult *match in [matches reverseObjectEnumerator]) {
        NSURL *url = match.URL;
        if (!url || !KyoTokIsTikTokShareHost(url.host)) continue;
        NSURL *cleaned = KyoTokCleanTikTokURL(url);
        if (cleaned && ![cleaned.absoluteString isEqualToString:url.absoluteString]) {
            [result replaceCharactersInRange:match.range withString:cleaned.absoluteString];
            changed = YES;
        }
    }
    return changed ? [result copy] : text;
}

static NSArray *KyoTokCleanPasteboardItems(NSArray *items) {
    if (![items isKindOfClass:NSArray.class]) return items;
    NSMutableArray *out = [NSMutableArray arrayWithCapacity:items.count];
    for (id entry in items) {
        if (![entry isKindOfClass:NSDictionary.class]) {
            [out addObject:entry];
            continue;
        }
        NSMutableDictionary *item = [entry mutableCopy];
        [entry enumerateKeysAndObjectsUsingBlock:^(id key, id value, __unused BOOL *stop) {
            if ([value isKindOfClass:NSString.class]) item[key] = KyoTokCleanTikTokText(value);
            else if ([value isKindOfClass:NSURL.class]) item[key] = KyoTokCleanTikTokURL(value);
        }];
        [out addObject:item];
    }
    return out;
}

%group LinkCleanerHooks

%hook UIPasteboard

- (void)setString:(NSString *)string {
    if (!KyoTokLinkCleanInProgress &&
        [KyoTokSettings boolForKey:@"clean_share_links"] &&
        [string isKindOfClass:[NSString class]]) {
        KyoTokLinkCleanInProgress = YES;
        NSString *cleaned = KyoTokCleanTikTokText(string);
        %orig(cleaned);
        KyoTokLinkCleanInProgress = NO;
        return;
    }
    %orig(string);
}

- (void)setStrings:(NSArray<NSString *> *)strings {
    if (!KyoTokLinkCleanInProgress &&
        [KyoTokSettings boolForKey:@"clean_share_links"] &&
        [strings isKindOfClass:[NSArray class]]) {
        KyoTokLinkCleanInProgress = YES;
        NSMutableArray<NSString *> *out = [NSMutableArray arrayWithCapacity:strings.count];
        for (id item in strings) {
            [out addObject:([item isKindOfClass:[NSString class]] ? KyoTokCleanTikTokText((NSString *)item) : item)];
        }
        %orig(out);
        KyoTokLinkCleanInProgress = NO;
        return;
    }
    %orig(strings);
}

- (void)setURL:(NSURL *)url {
    if (!KyoTokLinkCleanInProgress &&
        [KyoTokSettings boolForKey:@"clean_share_links"] &&
        [url isKindOfClass:[NSURL class]]) {
        KyoTokLinkCleanInProgress = YES;
        %orig(KyoTokCleanTikTokURL(url));
        KyoTokLinkCleanInProgress = NO;
        return;
    }
    %orig(url);
}

- (void)setURLs:(NSArray<NSURL *> *)urls {
    if (!KyoTokLinkCleanInProgress &&
        [KyoTokSettings boolForKey:@"clean_share_links"] &&
        [urls isKindOfClass:[NSArray class]]) {
        KyoTokLinkCleanInProgress = YES;
        NSMutableArray<NSURL *> *out = [NSMutableArray arrayWithCapacity:urls.count];
        for (id item in urls) {
            [out addObject:([item isKindOfClass:[NSURL class]] ? KyoTokCleanTikTokURL((NSURL *)item) : item)];
        }
        %orig(out);
        KyoTokLinkCleanInProgress = NO;
        return;
    }
    %orig(urls);
}

- (void)setItems:(NSArray<NSDictionary<NSString *, id> *> *)items {
    if (KyoTokLinkCleanInProgress || ![KyoTokSettings boolForKey:@"clean_share_links"]) {
        %orig(items);
        return;
    }
    KyoTokLinkCleanInProgress = YES;
    @try {
        %orig(KyoTokCleanPasteboardItems(items));
    } @finally {
        KyoTokLinkCleanInProgress = NO;
    }
}

- (void)setItems:(NSArray<NSDictionary<NSString *, id> *> *)items options:(NSDictionary *)options {
    if (KyoTokLinkCleanInProgress || ![KyoTokSettings boolForKey:@"clean_share_links"]) {
        %orig(items, options);
        return;
    }
    KyoTokLinkCleanInProgress = YES;
    @try {
        %orig(KyoTokCleanPasteboardItems(items), options);
    } @finally {
        KyoTokLinkCleanInProgress = NO;
    }
}

%end

%hook UIActivityViewController

- (instancetype)initWithActivityItems:(NSArray *)activityItems
                applicationActivities:(NSArray<__kindof UIActivity *> *)applicationActivities {
    if ([KyoTokSettings boolForKey:@"clean_share_links"] &&
        [activityItems isKindOfClass:[NSArray class]] &&
        activityItems.count > 0) {
        NSMutableArray *cleaned = [NSMutableArray arrayWithCapacity:activityItems.count];
        for (id item in activityItems) {
            if ([item isKindOfClass:[NSURL class]]) {
                [cleaned addObject:KyoTokCleanTikTokURL((NSURL *)item)];
            } else if ([item isKindOfClass:[NSString class]]) {
                [cleaned addObject:KyoTokCleanTikTokText((NSString *)item)];
            } else {
                [cleaned addObject:item];
            }
        }
        return %orig(cleaned, applicationActivities);
    }
    return %orig(activityItems, applicationActivities);
}

%end

%end

%group ShareLinkModelHooks

%hook AWECopyLinkShareChannel

- (BOOL)share {
    if (![KyoTokSettings boolForKey:@"clean_share_links"]) return %orig;
    AWEAwemeModel *post = [[self context] aweme];
    NSString *shareURL = [post shareURL];
    NSURL *url = [shareURL isKindOfClass:NSString.class] ? [NSURL URLWithString:shareURL] : nil;
    NSString *itemID = [post itemID];
    if (!KyoTokIsShareLink(url) || KyoTokIsShortPostLink(url) || !itemID.length ||
        ![url.path.lastPathComponent isEqualToString:itemID]) return %orig;
    NSMutableDictionary *thread = NSThread.currentThread.threadDictionary;
    thread[KyoTokCopyPostURLKey] = KyoTokCleanTikTokURL(url);
    @try {
        return %orig;
    } @finally {
        [thread removeObjectForKey:KyoTokCopyPostURLKey];
    }
}

%end

%hook AWEShareLinkModel

- (NSString *)textForCopy {
    NSString *orig = %orig;
    if ([KyoTokSettings boolForKey:@"clean_share_links"] && [orig isKindOfClass:[NSString class]]) {
        return KyoTokCleanTikTokText(orig);
    }
    return orig;
}

- (void)setTextForCopy:(NSString *)text {
    if ([KyoTokSettings boolForKey:@"clean_share_links"] && [text isKindOfClass:[NSString class]]) {
        %orig(KyoTokCleanTikTokText(text));
        return;
    }
    %orig(text);
}

- (BOOL)shouldGetPersistentShortURL {
    if ([KyoTokSettings boolForKey:@"clean_share_links"]) {
        NSString *text = [self textForCopy];
        NSURL *url = [text isKindOfClass:NSString.class] ? [NSURL URLWithString:text] : nil;
        if (KyoTokIsShareLink(url) && !KyoTokIsShortPostLink(url)) return NO;
    }
    return %orig;
}

%end

%end

void KyoTokInitLinkCleanerHooks(void) {
    %init(LinkCleanerHooks);
    if (objc_getClass("AWEShareLinkModel")) {
        %init(ShareLinkModelHooks);
    }
}
