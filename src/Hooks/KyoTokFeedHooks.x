%config(generator=internal);
#import "KyoTokHooksPrivate.h"

static CFTimeInterval KyoTokLastAutoScrollTime = 0.0;
static BOOL KyoTokBypassLikeConfirm = NO;
static BOOL KyoTokBypassFollowConfirm = NO;
static __weak UIAlertController *KyoTokRepostAlert;
static __thread BOOL KyoTokReadingAdTraits;
static __thread BOOL KyoTokReadingShopTraits;

static id KyoTokExtractAwemeFromFeedItem(id item) {
    if (!item) return nil;
    if ([item isKindOfClass:%c(AWEAwemeModel)]) {
        return item;
    }
    if ([item respondsToSelector:@selector(aweme)]) {
        id inner = [(AWEConcernCardModel *)item aweme];
        if (inner) return inner;
    }
    return nil;
}

static BOOL KyoTokModelIsAd(id item) {
    if (!item) return NO;
    id model = KyoTokExtractAwemeFromFeedItem(item) ?: item;
    if ([model respondsToSelector:@selector(isAds)] && [model isAds]) {
        return YES;
    }
    if ([model respondsToSelector:@selector(isAdsOrPseudoAds)] && [model isAdsOrPseudoAds]) {
        return YES;
    }
    if ([model respondsToSelector:@selector(isSoftAds)] && [model isSoftAds]) {
        return YES;
    }
    if ([model respondsToSelector:@selector(hasAd)] && [model hasAd]) {
        return YES;
    }
    if ([model respondsToSelector:@selector(isCPCAd)] && [model isCPCAd]) {
        return YES;
    }
    if ([model respondsToSelector:@selector(isNoAccountAd)] && [model isNoAccountAd]) {
        return YES;
    }
    if ([model respondsToSelector:@selector(isTTLiveTopview)] && [model isTTLiveTopview]) {
        return YES;
    }
    if ([model respondsToSelector:@selector(adInfo)] && [model adInfo] != nil) {
        return YES;
    }
    if ([model respondsToSelector:@selector(originAdInfo)] && [model originAdInfo] != nil) {
        return YES;
    }
    if ([model respondsToSelector:@selector(adOrPseudoAdModel)] && [model adOrPseudoAdModel] != nil) {
        return YES;
    }
    if ([model respondsToSelector:@selector(cidForAdsOrPseudoAds)]) {
        NSString *cid = [model cidForAdsOrPseudoAds];
        if ([cid isKindOfClass:[NSString class]] && cid.length > 0 && ![cid isEqualToString:@"0"]) {
            return YES;
        }
    }
    if (![model respondsToSelector:@selector(canAwesomeSplashShow)]) return NO;
    BOOL readingTraits = KyoTokReadingAdTraits;
    KyoTokReadingAdTraits = YES;
    @try {
        return [model canAwesomeSplashShow];
    } @finally {
        KyoTokReadingAdTraits = readingTraits;
    }
}

static BOOL KyoTokModelIsLive(id item) {
    if (!item) return NO;
    id model = KyoTokExtractAwemeFromFeedItem(item) ?: item;
    if ([model respondsToSelector:@selector(isLive)] && [model isLive]) {
        return YES;
    }
    if ([model respondsToSelector:@selector(awemeType)] && [model awemeType] == 101) {
        return YES;
    }
    return NO;
}

static BOOL KyoTokModelIsSlideshow(id item) {
    if (!item) return NO;
    AWEAwemeModel *model = (AWEAwemeModel *)(KyoTokExtractAwemeFromFeedItem(item) ?: item);
    if ([model respondsToSelector:@selector(awemeType)] && [model awemeType] == 150) {
        return YES;
    }
    if ([model respondsToSelector:@selector(isPhotoClip)] && [model isPhotoClip]) {
        return YES;
    }
    if ([model respondsToSelector:@selector(photoAlbum)]) {
        AWEPhotoAlbumModel *album = [model photoAlbum];
        if (album && [album respondsToSelector:@selector(photos)] && [album photos].count > 0) {
            return YES;
        }
    }
    if ([model respondsToSelector:@selector(images)]) {
        NSArray *imgs = [model images];
        if ([imgs isKindOfClass:[NSArray class]] && imgs.count > 0) {
            return YES;
        }
    }
    return NO;
}

static double KyoTokModelVideoDurationSec(AWEAwemeModel *model) {
    if (!model || ![model respondsToSelector:@selector(video)]) return 0.0;
    AWEVideoModel *video = [model video];
    if (!video) return 0.0;
    if ([video respondsToSelector:@selector(durationS)]) {
        double sec = [video durationS];
        if (sec > 0.1 && sec < 86400.0) return sec;
    }
    NSNumber *raw = nil;
    if ([video respondsToSelector:@selector(realDuration)]) raw = [video realDuration];
    if (!raw && [video respondsToSelector:@selector(duration)]) raw = [video duration];
    if ([raw isKindOfClass:[NSNumber class]]) {
        double val = raw.doubleValue;
        if (val > 600.0) return val / 1000.0;
        if (val > 0.1) return val;
    }
    return 0.0;
}

static BOOL KyoTokModelMatchesStopWords(AWEAwemeModel *model, NSArray<NSString *> *tokens) {
    if (!model || tokens.count == 0) return NO;
    NSMutableString *haystack = [NSMutableString string];
    NSMutableSet<NSString *> *hashtags = [NSMutableSet set];
    if ([model respondsToSelector:@selector(descriptionString)]) {
        NSString *caption = [model descriptionString];
        if ([caption isKindOfClass:NSString.class] && caption.length) {
            [haystack appendFormat:@"%@ ", caption];
            static NSRegularExpression *tagPattern;
            static dispatch_once_t once;
            dispatch_once(&once, ^{
                tagPattern = [NSRegularExpression regularExpressionWithPattern:@"(?<![\\p{L}\\p{M}\\p{N}_])#[\\p{L}\\p{M}\\p{N}_]+"
                                                                       options:0 error:NULL];
            });
            [tagPattern enumerateMatchesInString:caption options:0 range:NSMakeRange(0, caption.length)
                                      usingBlock:^(NSTextCheckingResult *tag, __unused NSMatchingFlags flags, __unused BOOL *stop) {
                if (tag) [hashtags addObject:[caption substringWithRange:tag.range].lowercaseString];
            }];
        }
    }
    if ([model respondsToSelector:@selector(challengeList)]) {
        NSArray *challenges = [model challengeList];
        if ([challenges isKindOfClass:NSArray.class]) {
            for (AWEChallengeModel *challenge in challenges) {
                if (![challenge respondsToSelector:@selector(challengeName)]) continue;
                NSString *name = [challenge challengeName];
                if (![name isKindOfClass:NSString.class] || !name.length) continue;
                NSString *tag = [name hasPrefix:@"#"] ? name : [@"#" stringByAppendingString:name];
                [hashtags addObject:tag.lowercaseString];
                [haystack appendFormat:@"%@ ", tag];
            }
        }
    }
    if ([model respondsToSelector:@selector(author)]) {
        AWEUserModel *author = [model author];
        NSString *nickname = [author respondsToSelector:@selector(nickname)] ? [author nickname] : nil;
        NSString *username = [author respondsToSelector:@selector(uniqueID)] ? [author uniqueID] : nil;
        if ([nickname isKindOfClass:NSString.class] && nickname.length) [haystack appendFormat:@"%@ ", nickname];
        if ([username isKindOfClass:NSString.class] && username.length) [haystack appendFormat:@"@%@", username];
    }
    NSString *lowercase = haystack.lowercaseString;
    for (NSString *token in tokens) {
        if ([token hasPrefix:@"#"] ? [hashtags containsObject:token] : [lowercase containsString:token]) return YES;
    }
    return NO;
}

static BOOL KyoTokModelIsPromoOrSurveyCard(id item) {
    if (!item) return NO;
    AWEAwemeModel *model = (AWEAwemeModel *)(KyoTokExtractAwemeFromFeedItem(item) ?: item);
    if ([model respondsToSelector:@selector(isCampaignShareCard)] && [model isCampaignShareCard]) {
        return YES;
    }
    if ([model respondsToSelector:@selector(isUserRecommendBigCard)] && [model isUserRecommendBigCard]) {
        return YES;
    }
    if ([model respondsToSelector:@selector(revealStoryPromoCardInfo)] && [model revealStoryPromoCardInfo] != nil) {
        return YES;
    }
    // Filter standalone survey/poll cards that have no real video or photo album content.
    BOOL hasSurvey;
    BOOL readingTraits = KyoTokReadingShopTraits;
    KyoTokReadingShopTraits = YES;
    @try {
        hasSurvey = ([model respondsToSelector:@selector(surveyInfo)] && [model surveyInfo] != nil) ||
            ([model respondsToSelector:@selector(realSurveyInfo)] && [model realSurveyInfo] != nil) ||
            ([model respondsToSelector:@selector(onboardingSurvey)] && [model onboardingSurvey] != nil) ||
            ([model respondsToSelector:@selector(personalizedOnboardingSurvey)] && [model personalizedOnboardingSurvey] != nil);
    } @finally {
        KyoTokReadingShopTraits = readingTraits;
    }
    if (hasSurvey) {
        BOOL hasVideo = ([model respondsToSelector:@selector(video)] && [model video] != nil);
        BOOL hasPhotos = KyoTokModelIsSlideshow(model);
        if (!hasVideo && !hasPhotos) return YES;
    }
    return NO;
}

static BOOL KyoTokAnchorIsShopOrPromo(id anchor) {
    if (!anchor) return NO;
    AWEI18nAnchorModel *a = (AWEI18nAnchorModel *)anchor;
    if ([a respondsToSelector:@selector(ec_isExpandProductAnchor)] && [a ec_isExpandProductAnchor]) {
        return YES;
    }
    if ([a respondsToSelector:@selector(mostRelevantProductId)]) {
        NSString *pid = [a mostRelevantProductId];
        if ([pid isKindOfClass:[NSString class]] && pid.length > 0) return YES;
    }
    if ([a respondsToSelector:@selector(type)]) {
        NSInteger t = [a type];
        // TikTok Shop / E-Commerce product & showcase anchor types (33, 35).
        if (t == 35 || t == 33) return YES;
    }
    NSArray<NSString *> *keys = @[ @"anchorName", @"keyword", @"schema", @"url", @"anchorDescription" ];
    NSArray<NSString *> *markers = @[
        @"tiktok shop", @"shop_product", @"ecommerce", @"ec_product", @"ec_pdp",
        @"product_detail", @"shopping_cart", @"shop/pdp", @"mall", @"buy now",
        @"корзин", @"магазин", @"товар"
    ];
    for (NSString *selName in keys) {
        SEL sel = NSSelectorFromString(selName);
        if (![a respondsToSelector:sel]) continue;
        @try {
            id val = [a valueForKey:selName];
            if (![val isKindOfClass:[NSString class]] || [(NSString *)val length] == 0) continue;
            NSString *low = [(NSString *)val lowercaseString];
            for (NSString *m in markers) {
                if ([low containsString:m]) return YES;
            }
        } @catch (__unused NSException *ex) {}
    }
    return NO;
}

static BOOL KyoTokModelHasShopAnchor(id model) {
    BOOL readingTraits = KyoTokReadingShopTraits;
    KyoTokReadingShopTraits = YES;
    @try {
        if ([model respondsToSelector:@selector(i18nAnchors)]) {
            NSArray *anchors = [(AWEAwemeModel *)model i18nAnchors];
            if ([anchors isKindOfClass:NSArray.class]) {
                for (id anchor in anchors) {
                    if (KyoTokAnchorIsShopOrPromo(anchor)) return YES;
                }
            }
        }
        return ([model respondsToSelector:@selector(productData)] && [model productData] != nil) ||
            ([model respondsToSelector:@selector(productInfo)] && [model productInfo] != nil);
    } @finally {
        KyoTokReadingShopTraits = readingTraits;
    }
}

static const char KyoTokShopHiddenViewKey;

static void KyoTokSetPromoHidden(UIView *view, BOOL hidden) {
    if (hidden && view && !view.hidden) {
        objc_setAssociatedObject(view, &KyoTokShopHiddenViewKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        view.hidden = YES;
    } else if (!hidden && objc_getAssociatedObject(view, &KyoTokShopHiddenViewKey)) {
        objc_setAssociatedObject(view, &KyoTokShopHiddenViewKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        view.hidden = NO;
    }
}

id KyoTokFilterFeedArray(id array) {
    if (![array isKindOfClass:[NSArray class]]) return array;
    BOOL blockAds = [KyoTokSettings boolForKey:@"adblock"];
    BOOL blockLive = [KyoTokSettings boolForKey:@"hide_live"];
    BOOL hideShopPromo = [KyoTokSettings boolForKey:@"hide_shop_promo"];
    BOOL feedFiltersOn = [KyoTokSettings boolForKey:@"feed_filters"];
    BOOL hideSlideshows = feedFiltersOn && [KyoTokSettings boolForKey:@"hide_slideshows"];
    NSInteger maxDurSec = feedFiltersOn ? [KyoTokSettings feedMaxDurationSec] : 0;
    NSArray<NSString *> *stopTokens = feedFiltersOn ? [KyoTokSettings feedStopWordTokens] : @[];
    BOOL anyCustomFilter = hideSlideshows || maxDurSec > 0 || stopTokens.count > 0;

    if (!blockAds && !blockLive && !hideShopPromo && !anyCustomFilter) return array;

    NSArray *source = (NSArray *)array;
    if (source.count == 0) return array;

    NSMutableArray *filtered = [NSMutableArray arrayWithCapacity:source.count];

    for (id item in source) {
        if (blockAds && KyoTokModelIsAd(item)) continue;

        if (blockLive && KyoTokModelIsLive(item)) continue;
        if (hideShopPromo && KyoTokModelIsPromoOrSurveyCard(item)) continue;
        if (anyCustomFilter) {
            AWEAwemeModel *aweme = (AWEAwemeModel *)(KyoTokExtractAwemeFromFeedItem(item) ?: item);
            if (hideSlideshows && KyoTokModelIsSlideshow(aweme)) continue;
            if (maxDurSec > 0) {
                double dur = KyoTokModelVideoDurationSec(aweme);
                if (dur > (double)maxDurSec) continue;
            }
            if (stopTokens.count > 0 && KyoTokModelMatchesStopWords(aweme, stopTokens)) continue;
        }
        [filtered addObject:item];
    }

    if (filtered.count == source.count) {
        return array;
    }
    if ([array isKindOfClass:[NSMutableArray class]]) {
        return filtered;
    }
    return [filtered copy];
}


static void KyoTokTriggerAutoScrollNextVideo(UIViewController *sourceVC) {
    if (![KyoTokSettings boolForKey:@"auto_scroll"]) return;
    if (sourceVC && (!sourceVC.isViewLoaded || sourceVC.view.window == nil)) return;

    AWENewFeedTableViewController *feedVC = KyoTokCurrentFeedTableController();
    if (!feedVC || !feedVC.isViewLoaded || feedVC.view.window == nil) return;

    // Do not auto-scroll if comments, share sheet, or another modal is currently presented.
    UIViewController *root = feedVC.view.window.rootViewController;
    if (root.presentedViewController && !root.presentedViewController.isBeingDismissed) {
        return;
    }

    CFTimeInterval now = CACurrentMediaTime();
    if (now - KyoTokLastAutoScrollTime < 1.2) {
        return;
    }

    UITableView *tableView = nil;
    NSInteger currentIndex = NSNotFound;
    TTKFeedTableViewService *svc = nil;

    if ([feedVC respondsToSelector:@selector(tableViewService)]) {
        svc = [feedVC tableViewService];
        if ([svc respondsToSelector:@selector(tableView)]) {
            tableView = [svc tableView];
        }
        if ([svc respondsToSelector:@selector(currentPlayIndex)]) {
            currentIndex = [svc currentPlayIndex];
        }
    }
    if (!tableView && [feedVC respondsToSelector:@selector(tableView)]) {
        tableView = [feedVC tableView];
    }
    if (![tableView isKindOfClass:[UITableView class]]) return;
    if (tableView.isDragging || tableView.isTracking || tableView.isDecelerating) return;

    if (currentIndex == NSNotFound || currentIndex < 0) {
        NSArray<NSIndexPath *> *visible = tableView.indexPathsForVisibleRows;
        if (visible.count > 0) {
            currentIndex = visible.firstObject.row;
        }
    }
    if (currentIndex == NSNotFound || currentIndex < 0) return;

    NSInteger totalRows = [tableView numberOfRowsInSection:0];
    NSInteger nextRow = currentIndex + 1;
    if (nextRow >= totalRows) return;

    KyoTokLastAutoScrollTime = now;
    NSIndexPath *nextPath = [NSIndexPath indexPathForRow:nextRow inSection:0];
    dispatch_async(dispatch_get_main_queue(), ^{
        if (svc && [svc respondsToSelector:@selector(scrollToRowAtIndexPath:atScrollPosition:animated:)]) {
            [svc scrollToRowAtIndexPath:nextPath
                       atScrollPosition:UITableViewScrollPositionTop
                               animated:YES];
        } else {
            [tableView scrollToRowAtIndexPath:nextPath
                             atScrollPosition:UITableViewScrollPositionTop
                                     animated:YES];
        }
    });
}


static BOOL KyoTokShouldConfirmLikeForManager(TTKFeedInteractionLikeManager *manager) {
    if (KyoTokBypassLikeConfirm || ![KyoTokSettings boolForKey:@"confirm_like"]) {
        return NO;
    }
    if ([manager respondsToSelector:@selector(model)]) {
        id aweme = [manager model];
        if ([aweme respondsToSelector:@selector(userDigged)] && [aweme userDigged]) {
            return NO;
        }
    }
    return YES;
}

static void KyoTokPresentLikeConfirmation(void (^onConfirm)(void)) {
    UIViewController *presenter = KyoTokTopHostViewController();
    if (!presenter) {
        if (onConfirm) onConfirm();
        return;
    }
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:KyoTokL(@"Поставить лайк?", @"Like this video?")
                                            message:nil
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Отмена", @"Cancel")
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Лайк", @"Like")
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        KyoTokBypassLikeConfirm = YES;
        if (onConfirm) onConfirm();
        KyoTokBypassLikeConfirm = NO;
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

static void KyoTokPresentFollowConfirmation(NSString *authorName, void (^onConfirm)(void)) {
    UIViewController *presenter = KyoTokTopHostViewController();
    if (!presenter) {
        if (onConfirm) onConfirm();
        return;
    }
    NSString *msg = authorName.length > 0 ? authorName : nil;
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:KyoTokL(@"Подписаться?", @"Follow this user?")
                                            message:msg
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Отмена", @"Cancel")
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Подписаться", @"Follow")
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        KyoTokBypassFollowConfirm = YES;
        if (onConfirm) onConfirm();
        KyoTokBypassFollowConfirm = NO;
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

static void KyoTokCancelRepost(TTKUpvoteDataControllerPublishModel *model) {
    void (^completion)(NSError *) = [model completion];
    if (completion) completion([NSError errorWithDomain:NSCocoaErrorDomain code:NSUserCancelledError userInfo:nil]);
}

static void KyoTokPresentRepostConfirmation(TTKUpvoteDataControllerPublishModel *model, dispatch_block_t publish) {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ KyoTokPresentRepostConfirmation(model, publish); });
        return;
    }
    UIViewController *presenter = KyoTokTopHostViewController();
    if (KyoTokRepostAlert || !presenter.viewIfLoaded.window || presenter.presentedViewController ||
        [presenter isKindOfClass:UIAlertController.class]) {
        KyoTokCancelRepost(model);
        return;
    }
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:KyoTokL(@"Репостнуть видео?", @"Repost this video?")
                                            message:nil preferredStyle:UIAlertControllerStyleAlert];
    KyoTokRepostAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokTr(@"Отмена") style:UIAlertActionStyleCancel
                                           handler:^(__unused UIAlertAction *action) { KyoTokCancelRepost(model); }]];
    [alert addAction:[UIAlertAction actionWithTitle:KyoTokL(@"Репост", @"Repost") style:UIAlertActionStyleDefault
                                           handler:^(__unused UIAlertAction *action) {
        BOOL previous = KyoTokBypassRepostConfirm;
        KyoTokBypassRepostConfirm = YES;
        @try {
            publish();
        } @finally {
            KyoTokBypassRepostConfirm = previous;
        }
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}


static UIView *KyoTokExtractViewFromItem(id item) {
    if (!item) return nil;
    if ([item isKindOfClass:[UIView class]]) return (UIView *)item;
    if ([item respondsToSelector:@selector(view)]) {
        UIView *v = [(id<KyoTokViewProviding>)item view];
        if ([v isKindOfClass:[UIView class]]) return v;
    }
    if ([item respondsToSelector:@selector(customView)]) {
        UIView *v = [(id<KyoTokViewProviding>)item customView];
        if ([v isKindOfClass:[UIView class]]) return v;
    }
    return nil;
}

BOOL KyoTokHasDimmedAncestor(UIView *view) {
    UIView *cursor = view.superview;
    NSInteger depth = 0;
    while (cursor && depth < 8) {
        if (cursor.alpha > 0.05 && cursor.alpha <= KyoTokOLEDHUDAlpha + 0.05) {
            return YES;
        }
        cursor = cursor.superview;
        depth++;
    }
    return NO;
}

static void KyoTokApplyAlphaToUniqueRoots(NSArray<UIView *> *candidates, BOOL oledDim, CGFloat dimAlpha) {
    if (candidates.count == 0) return;
    NSMutableArray<UIView *> *unique = [NSMutableArray arrayWithCapacity:candidates.count];
    for (UIView *v in candidates) {
        if ([v isKindOfClass:[UIView class]] && ![unique containsObject:v]) {
            [unique addObject:v];
        }
    }
    KyoTokSettingOLEDAlpha = YES;
    if (!oledDim) {
        for (UIView *v in unique) {
            if (v.alpha > 0.05) {
                v.alpha = 1.0;
            }
        }
        KyoTokSettingOLEDAlpha = NO;
        return;
    }
    CGSize screenSz = UIScreen.mainScreen.bounds.size;
    for (UIView *v in unique) {
        // Never dim a large/full-screen container that could wrap the video player itself.
        if (CGRectGetWidth(v.bounds) > screenSz.width * 0.72 &&
            CGRectGetHeight(v.bounds) > screenSz.height * 0.45) {
            if (v.alpha > 0.05 && v.alpha < 0.99) {
                v.alpha = 1.0;
            }
            continue;
        }
        BOOL hasAncestor = NO;
        for (UIView *other in unique) {
            if (other != v && [v isDescendantOfView:other]) {
                hasAncestor = YES;
                break;
            }
        }
        if (hasAncestor) {
            if (v.alpha > 0.05 && v.alpha < 0.99) {
                v.alpha = 1.0;
            }
            continue;
        }
        if (v.alpha > 0.05) {
            v.alpha = dimAlpha;
        }
    }
    KyoTokSettingOLEDAlpha = NO;
}

void KyoTokApplyOLEDToTabBarController(TTKTabBarController *tabVC, BOOL oledDim) {
    if (!tabVC) return;
    NSMutableArray<UIView *> *views = [NSMutableArray array];
    if ([tabVC respondsToSelector:@selector(tabBar)]) {
        UIView *v = [tabVC tabBar];
        if ([v isKindOfClass:[UIView class]]) [views addObject:v];
    }
    if ([tabVC respondsToSelector:@selector(visualTabBar)]) {
        UIView *v = [tabVC visualTabBar];
        if ([v isKindOfClass:[UIView class]]) [views addObject:v];
    }
    KyoTokApplyAlphaToUniqueRoots(views, oledDim, KyoTokOLEDBarAlpha);
}

void KyoTokApplyOLEDToContainer(AWEFeedContainerViewController *container, BOOL oledDim) {
    if (!container) return;
    NSMutableArray<UIView *> *views = [NSMutableArray array];
    // Do NOT include tabContainerView: it wraps the full-screen feed/video viewport.
    if ([container respondsToSelector:@selector(topTabControlView)]) {
        UIView *v = [container topTabControlView];
        if ([v isKindOfClass:[UIView class]]) [views addObject:v];
    }
    if ([container respondsToSelector:@selector(tabControl)]) {
        UIView *v = [container tabControl];
        if ([v isKindOfClass:[UIView class]]) [views addObject:v];
    }
    if ([container respondsToSelector:@selector(searchEntranceView)]) {
        UIView *v = [container searchEntranceView];
        if ([v isKindOfClass:[UIView class]]) [views addObject:v];
    }
    if ([container respondsToSelector:@selector(searchEntranceBar)]) {
        UIView *v = [container searchEntranceBar];
        if ([v isKindOfClass:[UIView class]]) [views addObject:v];
    }
    if ([container respondsToSelector:@selector(MTLiveEntranceView)]) {
        UIView *v = [container MTLiveEntranceView];
        if ([v isKindOfClass:[UIView class]]) [views addObject:v];
    }
    if ([container respondsToSelector:@selector(coinStudioEntranceView)]) {
        UIView *v = [container coinStudioEntranceView];
        if ([v isKindOfClass:[UIView class]]) [views addObject:v];
    }
    if ([container respondsToSelector:@selector(specialEventEntranceView)]) {
        UIView *v = [container specialEventEntranceView];
        if ([v isKindOfClass:[UIView class]]) [views addObject:v];
    }
    if ([container respondsToSelector:@selector(teenModeEntranceView)]) {
        UIView *v = [container teenModeEntranceView];
        if ([v isKindOfClass:[UIView class]]) [views addObject:v];
    }
    if ([container respondsToSelector:@selector(sharePlayEntranceView)]) {
        UIView *v = [container sharePlayEntranceView];
        if ([v isKindOfClass:[UIView class]]) [views addObject:v];
    }
    NSArray<NSArray *> *groups = @[
        ([container respondsToSelector:@selector(feedTabCornerItems)] ? ([container feedTabCornerItems] ?: @[]) : @[]),
        ([container respondsToSelector:@selector(leftFeedTabCornerItems)] ? ([container leftFeedTabCornerItems] ?: @[]) : @[]),
        ([container respondsToSelector:@selector(rightFeedTabCornerItems)] ? ([container rightFeedTabCornerItems] ?: @[]) : @[]),
        ([container respondsToSelector:@selector(leftTabCornerItems)] ? ([container leftTabCornerItems] ?: @[]) : @[]),
        ([container respondsToSelector:@selector(rightTabCornerItems)] ? ([container rightTabCornerItems] ?: @[]) : @[]),
    ];
    for (NSArray *items in groups) {
        if (![items isKindOfClass:[NSArray class]]) continue;
        for (id item in items) {
            UIView *v = KyoTokExtractViewFromItem(item);
            if (v) [views addObject:v];
        }
    }
    KyoTokApplyAlphaToUniqueRoots(views, oledDim, KyoTokOLEDBarAlpha);
}

void KyoTokApplyOLEDToAllHUDElements(BOOL oledDim) {
    NSMutableArray<UIView *> *views = [NSMutableArray array];
    for (TTKFeedInteractionViewElement *elem in [KyoTokActiveHUDElements() allObjects]) {
        if ([elem respondsToSelector:@selector(viewIfLoaded)]) {
            UIView *v = [elem viewIfLoaded];
            if ([v isKindOfClass:[UIView class]]) {
                [views addObject:v];
            }
        }
    }
    KyoTokApplyAlphaToUniqueRoots(views, oledDim, KyoTokOLEDHUDAlpha);
}

static void KyoTokApplyOLEDToHUDElement(TTKFeedInteractionViewElement *elem, BOOL oledDim) {
    if (!elem || ![elem respondsToSelector:@selector(viewIfLoaded)]) return;
    UIView *v = [elem viewIfLoaded];
    if (![v isKindOfClass:[UIView class]] || v.alpha <= 0.05) return;
    if (!oledDim) {
        v.alpha = 1.0;
        return;
    }
    for (TTKFeedInteractionViewElement *other in [KyoTokActiveHUDElements() allObjects]) {
        if (other == elem || ![other respondsToSelector:@selector(viewIfLoaded)]) continue;
        UIView *ov = [other viewIfLoaded];
        if ([ov isKindOfClass:[UIView class]] && ov != v && [v isDescendantOfView:ov]) {
            return;
        }
    }
    v.alpha = KyoTokOLEDHUDAlpha;
}


static void KyoTokConfigureCountLabelForFullNumbers(UILabel *lbl) {
    if (![lbl isKindOfClass:[UILabel class]]) return;
    lbl.adjustsFontSizeToFitWidth = YES;
    lbl.minimumScaleFactor = 0.45;
    lbl.lineBreakMode = NSLineBreakByClipping;
    lbl.numberOfLines = 1;
}

static void KyoTokPatchCountLabelsInView(UIView *root, NSInteger exactValue) {
    if (!root || exactValue < 1000) return;
    NSString *exactText = KyoTokFormatExactNumber(exactValue);
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    NSUInteger head = 0;
    while (head < queue.count) {
        UIView *v = queue[head++];
        if ([v isKindOfClass:[UILabel class]]) {
            UILabel *lbl = (UILabel *)v;
            NSString *cur = lbl.text;
            if (KyoTokLooksLikeAbbreviatedCount(cur)) {
                lbl.text = exactText;
                KyoTokConfigureCountLabelForFullNumbers(lbl);
            }
        } else if ([v isKindOfClass:[UIButton class]]) {
            UIButton *btn = (UIButton *)v;
            NSString *cur = [btn titleForState:UIControlStateNormal];
            if (KyoTokLooksLikeAbbreviatedCount(cur)) {
                [btn setTitle:exactText forState:UIControlStateNormal];
                KyoTokConfigureCountLabelForFullNumbers(btn.titleLabel);
            }
        }
        [queue addObjectsFromArray:v.subviews];
    }
}

static void KyoTokScheduleExactCountPatch(TTKFeedInteractionViewElement *element, NSNumber *countNumber) {
    if (![KyoTokSettings boolForKey:@"full_numbers"]) return;
    if (!element || ![countNumber isKindOfClass:[NSNumber class]]) return;
    NSInteger val = countNumber.integerValue;
    if (val < 1000) return;
    __weak TTKFeedInteractionViewElement *weakElem = element;
    dispatch_async(dispatch_get_main_queue(), ^{
        TTKFeedInteractionViewElement *strongElem = weakElem;
        if (!strongElem || ![strongElem respondsToSelector:@selector(viewIfLoaded)]) return;
        KyoTokPatchCountLabelsInView([strongElem viewIfLoaded], val);
    });
}

void KyoTokRefreshActiveVideoButtons(void) {
    NSMapTable<AWEFeedVideoButton *, NSNumber *> *map = KyoTokVideoButtonNumbers();
    NSArray<AWEFeedVideoButton *> *buttons = [[map keyEnumerator] allObjects];
    for (AWEFeedVideoButton *btn in buttons) {
        NSNumber *num = [map objectForKey:btn];
        if (!num) continue;
        if ([btn respondsToSelector:@selector(p_invalidatePerfLabelCache)]) {
            [btn p_invalidatePerfLabelCache];
        }
        double maxW = [btn respondsToSelector:@selector(perfLastMaxWidth)] ? [btn perfLastMaxWidth] : 0.0;
        BOOL needLocal = [btn respondsToSelector:@selector(perfLastNeedLocal)] ? [btn perfLastNeedLocal] : YES;
        if ([btn respondsToSelector:@selector(setLabelStringWithNumber:needLocalFormat:maxWidth:)]) {
            [btn setLabelStringWithNumber:num.integerValue needLocalFormat:needLocal maxWidth:maxW];
        }
    }
}


#pragma mark - Feed Hooks (AdBlock, Hide Live, Auto-Scroll, Clean Feed, Confirm Like, OLED Dim)

%group FeedHooks

%hook AWENewFeedTableViewController

- (void)viewDidLoad {
    %orig;
    [KyoTokActiveFeedTables() addObject:self];
}

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    [KyoTokActiveFeedTables() addObject:self];
}

%end

%hook AWEHotListDataController

- (id)_refreshDataSourceWithArray:(id)array cleanRefresh:(BOOL)clean requestId:(id)reqId {
    KyoTokWeakAdd(KyoTokActiveDataControllers(), self);
    return %orig(KyoTokFilterFeedArray(array), clean, reqId);
}

- (id)awe_refreshDataSourceWithArray:(id)array cleanRefresh:(BOOL)clean requestId:(id)reqId {
    KyoTokWeakAdd(KyoTokActiveDataControllers(), self);
    return %orig(KyoTokFilterFeedArray(array), clean, reqId);
}

- (id)_loadmoreDataSourceWithArray:(id)array requestId:(id)reqId {
    KyoTokWeakAdd(KyoTokActiveDataControllers(), self);
    return %orig(KyoTokFilterFeedArray(array), reqId);
}

- (id)onlyFilterDuplicatedDatasourceWithArray:(id)array requestId:(id)reqId {
    KyoTokWeakAdd(KyoTokActiveDataControllers(), self);
    return KyoTokFilterFeedArray(%orig(KyoTokFilterFeedArray(array), reqId));
}

- (id)onlyFilterDuplicatedDatasourceWithArray:(id)array requestId:(id)reqId pullType:(NSInteger)pullType {
    KyoTokWeakAdd(KyoTokActiveDataControllers(), self);
    return KyoTokFilterFeedArray(%orig(KyoTokFilterFeedArray(array), reqId, pullType));
}

- (id)filterDuplicatedDatasourceWithArray:(id)array requestId:(id)reqId didGetDuplicatedArray:(id)dupBlock {
    KyoTokWeakAdd(KyoTokActiveDataControllers(), self);
    return KyoTokFilterFeedArray(%orig(KyoTokFilterFeedArray(array), reqId, dupBlock));
}

- (id)filterDuplicatedDatasourceWithArray:(id)array requestId:(id)reqId pullType:(NSInteger)pullType didGetDuplicatedArray:(id)dupBlock {
    KyoTokWeakAdd(KyoTokActiveDataControllers(), self);
    return KyoTokFilterFeedArray(%orig(KyoTokFilterFeedArray(array), reqId, pullType, dupBlock));
}

- (id)transferAwemeListIfNeededWithArray:(id)array pullType:(NSInteger)pullType {
    KyoTokWeakAdd(KyoTokActiveDataControllers(), self);
    id result = %orig(KyoTokFilterFeedArray(array), pullType);
    return KyoTokFilterFeedArray(result);
}

- (void)setDataSource:(id)dataSource {
    if (dataSource != nil) {
        KyoTokWeakAdd(KyoTokActiveDataControllers(), self);
    }
    %orig(KyoTokFilterFeedArray(dataSource));
}

- (id)cacheHotList {
    return KyoTokFilterFeedArray(%orig);
}

- (void)setCacheHotList:(id)list {
    %orig(KyoTokFilterFeedArray(list));
}

- (void)handleResponseModel:(id)model pullSuccess:(BOOL)success {
    if (model && [model respondsToSelector:@selector(awemeList)] && [model respondsToSelector:@selector(setAwemeList:)]) {
        id list = [(AWEAwemeResponseModel *)model awemeList];
        id filtered = KyoTokFilterFeedArray(list);
        if (filtered != list) [(AWEAwemeResponseModel *)model setAwemeList:filtered];
    }
    if (model && [KyoTokSettings boolForKey:@"adblock"] &&
        [model respondsToSelector:@selector(setAwesomeSplashList:)]) {
        [(AWEAwemeResponseModel *)model setAwesomeSplashList:@[]];
    }
    %orig(model, success);
}

- (void)handleResponseModel:(id)model pullType:(NSInteger)pullType pullSuccess:(BOOL)success {
    if (model && [model respondsToSelector:@selector(awemeList)] && [model respondsToSelector:@selector(setAwemeList:)]) {
        id list = [(AWEAwemeResponseModel *)model awemeList];
        id filtered = KyoTokFilterFeedArray(list);
        if (filtered != list) [(AWEAwemeResponseModel *)model setAwemeList:filtered];
    }
    if (model && [KyoTokSettings boolForKey:@"adblock"] &&
        [model respondsToSelector:@selector(setAwesomeSplashList:)]) {
        [(AWEAwemeResponseModel *)model setAwesomeSplashList:@[]];
    }
    %orig(model, pullType, success);
}

- (void)p_handleClientCacheWhenDataCallBack:(id)cacheData {
    if ([cacheData isKindOfClass:[NSArray class]]) {
        %orig(KyoTokFilterFeedArray(cacheData));
        return;
    }
    if (cacheData && [cacheData respondsToSelector:@selector(awemeList)] && [cacheData respondsToSelector:@selector(setAwemeList:)]) {
        id list = [(AWEAwemeResponseModel *)cacheData awemeList];
        id filtered = KyoTokFilterFeedArray(list);
        if (filtered != list) [(AWEAwemeResponseModel *)cacheData setAwemeList:filtered];
    }
    %orig(cacheData);
}

%end

%hook AWEAwemeResponseModel

- (id)awemeList {
    return KyoTokFilterFeedArray(%orig);
}

- (void)setAwemeList:(id)awemeList {
    %orig(KyoTokFilterFeedArray(awemeList));
}

- (id)awesomeSplashList {
    if ([KyoTokSettings boolForKey:@"adblock"]) {
        return @[];
    }
    return %orig;
}

- (void)setAwesomeSplashList:(id)list {
    if ([KyoTokSettings boolForKey:@"adblock"]) {
        %orig(@[]);
        return;
    }
    %orig(list);
}

- (BOOL)hasAd {
    if ([KyoTokSettings boolForKey:@"adblock"]) {
        return NO;
    }
    return %orig;
}

- (BOOL)isAdReloadingEnabled {
    if ([KyoTokSettings boolForKey:@"adblock"]) {
        return NO;
    }
    return %orig;
}

%end

%hook AWEAwemePreloadFeedManager

- (id)feedList {
    return KyoTokFilterFeedArray(%orig);
}

- (void)setFeedList:(id)feedList {
    %orig(KyoTokFilterFeedArray(feedList));
}

%end

%hook AWESmartFeedResponseModel

- (id)cardList {
    return KyoTokFilterFeedArray(%orig);
}

- (void)setCardList:(id)cardList {
    %orig(KyoTokFilterFeedArray(cardList));
}

- (id)mappedAwemeList {
    return KyoTokFilterFeedArray(%orig);
}

%end

%hook AWESmartFeedDataController

- (void)handleResponseModel:(id)model {
    KyoTokWeakAdd(KyoTokActiveSecondaryFeedControllers(), self);
    if (model && [model respondsToSelector:@selector(cardList)] && [model respondsToSelector:@selector(setCardList:)]) {
        id cards = [(AWESmartFeedResponseModel *)model cardList];
        id filtered = KyoTokFilterFeedArray(cards);
        if (filtered != cards) [(AWESmartFeedResponseModel *)model setCardList:filtered];
    }
    %orig(model);
}

- (void)applyLocalFollowFeedCacheIfNeeded:(id)cache clientCachedItems:(id)items params:(id)params completion:(id)completion {
    KyoTokWeakAdd(KyoTokActiveSecondaryFeedControllers(), self);
    %orig(KyoTokFilterFeedArray(cache), KyoTokFilterFeedArray(items), params, completion);
}

- (void)setDataSource:(id)dataSource {
    if (dataSource != nil) {
        KyoTokWeakAdd(KyoTokActiveSecondaryFeedControllers(), self);
    }
    %orig(KyoTokFilterFeedArray(dataSource));
}

%end

%hook TTKFriendsFeedResponseModel

- (id)items {
    return KyoTokFilterFeedArray(%orig);
}

- (void)setItems:(id)items {
    %orig(KyoTokFilterFeedArray(items));
}

- (id)mappedAwemeList {
    return KyoTokFilterFeedArray(%orig);
}

%end

%hook TTKFriendsFeedDataController

- (id)transferResponseToAwemeList:(id)response {
    KyoTokWeakAdd(KyoTokActiveSecondaryFeedControllers(), self);
    return KyoTokFilterFeedArray(%orig(response));
}

- (id)loadCacheListWithPullType:(NSInteger)pullType {
    KyoTokWeakAdd(KyoTokActiveSecondaryFeedControllers(), self);
    return KyoTokFilterFeedArray(%orig(pullType));
}

- (id)usableResponseForPreloadedResponse:(id)response {
    KyoTokWeakAdd(KyoTokActiveSecondaryFeedControllers(), self);
    id res = %orig(response);
    if (res && [res respondsToSelector:@selector(items)] && [res respondsToSelector:@selector(setItems:)]) {
        id list = [(TTKFriendsFeedResponseModel *)res items];
        id filtered = KyoTokFilterFeedArray(list);
        if (filtered != list) [(TTKFriendsFeedResponseModel *)res setItems:filtered];
    }
    return res;
}

- (void)setDataSource:(id)dataSource {
    if (dataSource != nil) {
        KyoTokWeakAdd(KyoTokActiveSecondaryFeedControllers(), self);
    }
    %orig(KyoTokFilterFeedArray(dataSource));
}

%end

%hook TTKFeedBaseDataController

- (id)_refreshDataSourceWithArray:(id)array cleanRefresh:(BOOL)clean requestId:(id)reqId {
    KyoTokWeakAdd(KyoTokActiveSecondaryFeedControllers(), self);
    return %orig(KyoTokFilterFeedArray(array), clean, reqId);
}

- (void)awe_refreshDataSourceWithArray:(id)array cleanRefresh:(BOOL)clean requestId:(id)reqId {
    KyoTokWeakAdd(KyoTokActiveSecondaryFeedControllers(), self);
    %orig(KyoTokFilterFeedArray(array), clean, reqId);
}

- (id)_loadmoreDataSourceWithArray:(id)array requestId:(id)reqId {
    KyoTokWeakAdd(KyoTokActiveSecondaryFeedControllers(), self);
    return %orig(KyoTokFilterFeedArray(array), reqId);
}

- (id)filterDuplicatedDatasourceWithArray:(id)array requestId:(id)reqId didGetDuplicatedArray:(id)dupBlock {
    KyoTokWeakAdd(KyoTokActiveSecondaryFeedControllers(), self);
    return KyoTokFilterFeedArray(%orig(KyoTokFilterFeedArray(array), reqId, dupBlock));
}

- (id)transferAwemeListIfNeededWithArray:(id)array {
    KyoTokWeakAdd(KyoTokActiveSecondaryFeedControllers(), self);
    return KyoTokFilterFeedArray(%orig(KyoTokFilterFeedArray(array)));
}

- (void)setDataSource:(id)dataSource {
    if (dataSource != nil) {
        KyoTokWeakAdd(KyoTokActiveSecondaryFeedControllers(), self);
    }
    %orig(KyoTokFilterFeedArray(dataSource));
}

%end

%hook AWEAwesomeSplashManager

- (BOOL)shouldShowAwesomeSplash {
    if ([KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig;
}

- (BOOL)hasAwesomeSplash {
    if ([KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig;
}

- (BOOL)likelyShowSplashInColdLaunch {
    if ([KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig;
}

- (BOOL)likelyShowSplashInColdLaunchWithCacheCheck:(BOOL)check {
    if ([KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig(check);
}

- (BOOL)likelyShowSplashInColdLaunchWithoutCacheCheck {
    if ([KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig;
}

- (BOOL)canShowSplashWithTabType:(NSInteger)tabType {
    if ([KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig(tabType);
}

- (BOOL)canShowSplashModelWithSplashID:(id)splashID {
    if ([KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig(splashID);
}

- (BOOL)coldLaunchCanShowSplashModelWithSplashID:(id)splashID checkCache:(BOOL)check {
    if ([KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig(splashID, check);
}

- (void)showAwesomeSplash {
    if ([KyoTokSettings boolForKey:@"adblock"]) return;
    %orig;
}

- (void)processAwesomeSplashModel:(id)model {
    if ([KyoTokSettings boolForKey:@"adblock"]) return;
    %orig(model);
}

- (void)prepareForAwesomeSplash {
    if ([KyoTokSettings boolForKey:@"adblock"]) return;
    %orig;
}

- (void)preloadAwemeWithSplashID:(id)splashID {
    if ([KyoTokSettings boolForKey:@"adblock"]) return;
    %orig(splashID);
}

- (void)pickedTopviewWithSplashID:(id)splashID {
    if ([KyoTokSettings boolForKey:@"adblock"]) return;
    %orig(splashID);
}

- (id)getModelWithSplashID:(id)splashID {
    if ([KyoTokSettings boolForKey:@"adblock"]) return nil;
    return %orig(splashID);
}

- (id)awesomeSplashList {
    if ([KyoTokSettings boolForKey:@"adblock"]) return @[];
    return %orig;
}

- (BOOL)shouldSkipOpenScreen {
    if ([KyoTokSettings boolForKey:@"adblock"]) return YES;
    return %orig;
}

- (BOOL)didPassClientCheckWithAd:(id)ad {
    if ([KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig(ad);
}

- (BOOL)didPassClientCheckWithoutModel {
    if ([KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig;
}

- (id)likelyShowBrandSafetySplashList {
    if ([KyoTokSettings boolForKey:@"adblock"]) return @[];
    return %orig;
}

- (id)canShowBrandSafetyHotLaunch:(NSInteger)arg {
    if ([KyoTokSettings boolForKey:@"adblock"]) return nil;
    return %orig(arg);
}

%end

%hook TTAdSplashUDPManager

- (BOOL)shouldShowAdWithUDPResult {
    if ([KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig;
}

- (BOOL)UDPDecideToShowSplash {
    if ([KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig;
}

%end

%hook AWESplashManager

- (void)tryToShowSplash {
    if ([KyoTokSettings boolForKey:@"adblock"]) return;
    %orig;
}

- (void)tryToShowSplashInSilent:(BOOL)silent {
    if ([KyoTokSettings boolForKey:@"adblock"]) return;
    %orig(silent);
}

- (BOOL)forceIgnoreCurrentShow {
    if ([KyoTokSettings boolForKey:@"adblock"]) return YES;
    return %orig;
}

%end

%hook BDASplashManager

- (void)displaySplashOnWindow:(id)window {
    if ([KyoTokSettings boolForKey:@"adblock"]) return;
    %orig(window);
}

- (void)showSplashControllerViewOnKeyWindow:(id)window model:(id)model {
    if ([KyoTokSettings boolForKey:@"adblock"]) return;
    %orig(window, model);
}

- (BOOL)shouldShowSplashAccordingToUDP {
    if ([KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig;
}

- (BOOL)shouldShowSplashAccordingToUDPAndPreloadData:(id)data {
    if ([KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig(data);
}

- (BOOL)didPassSplashShowCheckWithoutModel {
    if ([KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig;
}

%end

%hook AWEAwemeBaseViewController

- (void)containerWillDisplay {
    %orig;
    [KyoTokActiveFeedControllers() addObject:self];
    KyoTokInstallHoldSpeedGestureOnFeedVC(self);
    [KyoTokSettings postPetEvent:@"swipe"];
    KyoTokTriggerSwipeHapticIfEnabled();
    if ([KyoTokSettings boolForKey:@"clean_feed"] &&
        [self respondsToSelector:@selector(hideInteractionViews:)]) {
        [self hideInteractionViews:YES];
    }
}

- (void)containerDidEndDisplaying {
    KyoTokCancelHoldSpeed();
    %orig;
}

- (void)hideInteractionViews:(BOOL)hide {
    if ([KyoTokSettings boolForKey:@"clean_feed"]) {
        %orig(YES);
        return;
    }
    %orig(hide);
}

- (void)setPureMode:(BOOL)pureMode {
    if ([KyoTokSettings boolForKey:@"clean_feed"]) {
        %orig(YES);
        return;
    }
    %orig(pureMode);
}

- (void)setPureMode:(BOOL)pureMode animated:(BOOL)animated {
    if ([KyoTokSettings boolForKey:@"clean_feed"]) {
        %orig(YES, animated);
        return;
    }
    %orig(pureMode, animated);
}

- (void)playerWillLoopPlaying:(id)player {
    %orig(player);
    KyoTokTriggerAutoScrollNextVideo(self);
}

- (void)willResignActive {
    if ([KyoTokSettings boolForKey:@"background_play"]) {
        KyoTokEnsureBackgroundAudioSession();
        return;
    }
    %orig;
}

%end

%hook AWEFeedCellViewController

- (void)playerWillLoopPlaying:(id)player {
    %orig(player);
    KyoTokTriggerAutoScrollNextVideo(self);
}

- (void)willResignActive {
    if ([KyoTokSettings boolForKey:@"background_play"]) {
        KyoTokEnsureBackgroundAudioSession();
        return;
    }
    %orig;
}

%end

%hook TTKPlayInteractionAutoScrollManager

- (void)playerWillLoopPlaying:(id)player {
    %orig(player);
    KyoTokTriggerAutoScrollNextVideo(nil);
}

%end


%hook AWEFeedContainerViewController

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    [KyoTokActiveFeedContainers() addObject:self];
    KyoTokApplyOLEDToContainer(self, [KyoTokSettings boolForKey:@"oled_dim"]);
}

- (void)viewDidLayoutSubviews {
    %orig;
    [KyoTokActiveFeedContainers() addObject:self];
    if ([KyoTokSettings boolForKey:@"oled_dim"]) {
        KyoTokApplyOLEDToContainer(self, YES);
    }
}

- (void)relayoutTabCornerItemsIfNeeded {
    %orig;
    [KyoTokActiveFeedContainers() addObject:self];
    if ([KyoTokSettings boolForKey:@"oled_dim"]) {
        KyoTokApplyOLEDToContainer(self, YES);
    }
}

- (void)updateSegmentControlDisplay {
    %orig;
    [KyoTokActiveFeedContainers() addObject:self];
    if ([KyoTokSettings boolForKey:@"oled_dim"]) {
        KyoTokApplyOLEDToContainer(self, YES);
    }
}

- (void)setAccessoriesAlpha:(double)alpha animateDuration:(double)duration {
    if ([KyoTokSettings boolForKey:@"oled_dim"] && alpha > KyoTokOLEDBarAlpha) {
        %orig(KyoTokOLEDBarAlpha, duration);
        return;
    }
    %orig(alpha, duration);
}

- (void)setAccessoriesAlpha:(double)alpha animateDuration:(double)duration withContextBuilder:(id)builder {
    if ([KyoTokSettings boolForKey:@"oled_dim"] && alpha > KyoTokOLEDBarAlpha) {
        %orig(KyoTokOLEDBarAlpha, duration, builder);
        return;
    }
    %orig(alpha, duration, builder);
}

- (void)setAccessoriesAlpha:(double)alpha animation:(id)animation {
    if ([KyoTokSettings boolForKey:@"oled_dim"] && alpha > KyoTokOLEDBarAlpha) {
        %orig(KyoTokOLEDBarAlpha, animation);
        return;
    }
    %orig(alpha, animation);
}

- (void)setAccessoriesAlpha:(double)alpha animation:(id)animation withContextBuilder:(id)builder {
    if ([KyoTokSettings boolForKey:@"oled_dim"] && alpha > KyoTokOLEDBarAlpha) {
        %orig(KyoTokOLEDBarAlpha, animation, builder);
        return;
    }
    %orig(alpha, animation, builder);
}

- (void)holdStopPlayerWhenEnterBackground {
    if ([KyoTokSettings boolForKey:@"background_play"]) {
        KyoTokEnsureBackgroundAudioSession();
        return;
    }
    %orig;
}

%end

%hook TTKFeedInteractionRightContainerElement

- (void)componentViewDidLoad {
    %orig;
    [KyoTokActiveHUDElements() addObject:self];
    KyoTokApplyOLEDToHUDElement(self, [KyoTokSettings boolForKey:@"oled_dim"]);
    if ([self respondsToSelector:@selector(viewIfLoaded)]) {
        KyoTokStyleFeedRightRailView([self viewIfLoaded]);
        __weak typeof(self) weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            TTKFeedInteractionRightContainerElement *strongSelf = weakSelf;
            if (strongSelf) KyoTokStyleFeedRightRailView([strongSelf viewIfLoaded]);
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.42 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            TTKFeedInteractionRightContainerElement *strongSelf = weakSelf;
            if (strongSelf) KyoTokStyleFeedRightRailView([strongSelf viewIfLoaded]);
        });
    }
}

- (void)containerWillDisplay {
    %orig;
    [KyoTokActiveHUDElements() addObject:self];
    KyoTokApplyOLEDToHUDElement(self, [KyoTokSettings boolForKey:@"oled_dim"]);
    if ([self respondsToSelector:@selector(viewIfLoaded)]) {
        KyoTokStyleFeedRightRailView([self viewIfLoaded]);
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            TTKFeedInteractionRightContainerElement *strongSelf = weakSelf;
            if (strongSelf) KyoTokStyleFeedRightRailView([strongSelf viewIfLoaded]);
        });
    }
}

- (void)onScrollDidEnd {
    %orig;
    [KyoTokActiveHUDElements() addObject:self];
    if ([KyoTokSettings boolForKey:@"oled_dim"]) {
        KyoTokApplyOLEDToHUDElement(self, YES);
    }
    if ([self respondsToSelector:@selector(viewIfLoaded)]) {
        KyoTokStyleFeedRightRailView([self viewIfLoaded]);
    }
}

- (void)setElementViewAlpha:(double)alpha withContext:(id)context {
    if ([KyoTokSettings boolForKey:@"oled_dim"] && alpha > KyoTokOLEDHUDAlpha) {
        %orig(KyoTokOLEDHUDAlpha, context);
        return;
    }
    %orig(alpha, context);
}

- (void)setAlpha:(double)alpha animated:(BOOL)animated {
    if ([KyoTokSettings boolForKey:@"oled_dim"] && alpha > KyoTokOLEDHUDAlpha) {
        %orig(KyoTokOLEDHUDAlpha, animated);
        return;
    }
    %orig(alpha, animated);
}

%end

%hook TTKFeedInteractionLeftContainerElement

- (void)componentViewDidLoad {
    %orig;
    [KyoTokActiveHUDElements() addObject:self];
    KyoTokApplyOLEDToHUDElement(self, [KyoTokSettings boolForKey:@"oled_dim"]);
}

- (void)containerWillDisplay {
    %orig;
    [KyoTokActiveHUDElements() addObject:self];
    KyoTokApplyOLEDToHUDElement(self, [KyoTokSettings boolForKey:@"oled_dim"]);
}

- (void)setElementViewAlpha:(double)alpha withContext:(id)context {
    if ([KyoTokSettings boolForKey:@"oled_dim"] && alpha > KyoTokOLEDHUDAlpha) {
        %orig(KyoTokOLEDHUDAlpha, context);
        return;
    }
    %orig(alpha, context);
}

- (void)setAlpha:(double)alpha animated:(BOOL)animated {
    if ([KyoTokSettings boolForKey:@"oled_dim"] && alpha > KyoTokOLEDHUDAlpha) {
        %orig(KyoTokOLEDHUDAlpha, animated);
        return;
    }
    %orig(alpha, animated);
}

%end

%hook TTKFeedInteractionBottomActionContainerElement

- (void)loadComponentView {
    %orig;
    [KyoTokActiveHUDElements() addObject:self];
    KyoTokApplyOLEDToHUDElement(self, [KyoTokSettings boolForKey:@"oled_dim"]);
}

- (void)containerWillDisplay {
    %orig;
    [KyoTokActiveHUDElements() addObject:self];
    KyoTokApplyOLEDToHUDElement(self, [KyoTokSettings boolForKey:@"oled_dim"]);
}

%end

%hook TTKFeedInteractionTopContainerElement

- (void)containerWillDisplay {
    %orig;
    [KyoTokActiveHUDElements() addObject:self];
    KyoTokApplyOLEDToHUDElement(self, [KyoTokSettings boolForKey:@"oled_dim"]);
}

- (void)mountStateDidUpdate {
    %orig;
    [KyoTokActiveHUDElements() addObject:self];
    if ([KyoTokSettings boolForKey:@"oled_dim"]) {
        KyoTokApplyOLEDToHUDElement(self, YES);
    }
}

%end

%hook AWEPlayInteractionBottomElement

- (void)containerWillDisplay {
    %orig;
    [KyoTokActiveHUDElements() addObject:self];
    KyoTokApplyOLEDToHUDElement(self, [KyoTokSettings boolForKey:@"oled_dim"]);
}

- (void)mountStateDidUpdate {
    %orig;
    [KyoTokActiveHUDElements() addObject:self];
    if ([KyoTokSettings boolForKey:@"oled_dim"]) {
        KyoTokApplyOLEDToHUDElement(self, YES);
    }
}

%end

%hook AWEFeedVideoButton

- (void)layoutSubviews {
    %orig;
    KyoTokStyleFeedVideoButtonView(self);
}

- (void)setImage:(UIImage *)image {
    %orig(image);
    KyoTokStyleFeedVideoButtonView(self);
}

- (void)setImage:(UIImage *)image skipTemplate:(BOOL)skipTemplate {
    %orig(image, skipTemplate);
    KyoTokStyleFeedVideoButtonView(self);
}

- (void)_onTouchBegin {
    %orig;
    KyoTokNotifyFeedRailInteraction();
    KyoTokAnimateFeedButtonPress(self, YES);
}

- (void)_onTouchUpInside {
    %orig;
    KyoTokNotifyFeedRailInteraction();
    KyoTokAnimateFeedButtonPress(self, NO);
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    %orig(touches, event);
    KyoTokNotifyFeedRailInteraction();
    KyoTokAnimateFeedButtonPress(self, YES);
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    %orig(touches, event);
    KyoTokNotifyFeedRailInteraction();
    KyoTokAnimateFeedButtonPress(self, NO);
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    %orig(touches, event);
    KyoTokNotifyFeedRailInteraction();
    KyoTokAnimateFeedButtonPress(self, NO);
}

- (void)setLabelStringWithNumber:(NSInteger)number needLocalFormat:(BOOL)needLocalFormat maxWidth:(double)maxWidth {
    [KyoTokVideoButtonNumbers() setObject:@(number) forKey:self];
    %orig(number, needLocalFormat, maxWidth);
    if ([KyoTokSettings boolForKey:@"full_numbers"] && number >= 1000) {
        NSString *exact = KyoTokFormatExactNumber(number);
        [self setLabelString:exact];
        if ([self respondsToSelector:@selector(label)]) {
            UILabel *lbl = [self label];
            KyoTokConfigureCountLabelForFullNumbers(lbl);
            if ([lbl isKindOfClass:[UILabel class]] && ![lbl.text isEqualToString:exact]) {
                lbl.text = exact;
            }
        }
    }
}

- (void)setLabelString:(NSString *)labelString {
    %orig(labelString);
    if ([KyoTokSettings boolForKey:@"full_numbers"] && [self respondsToSelector:@selector(label)]) {
        KyoTokConfigureCountLabelForFullNumbers([self label]);
    }
}

- (void)setLabelString:(NSString *)labelString fontSize:(double)fontSize maxWidth:(double)maxWidth {
    %orig(labelString, fontSize, maxWidth);
    if ([KyoTokSettings boolForKey:@"full_numbers"] && [self respondsToSelector:@selector(label)]) {
        KyoTokConfigureCountLabelForFullNumbers([self label]);
    }
}

- (void)setEnableHDR:(BOOL)enable {
    if ([KyoTokSettings boolForKey:@"anti_hdr"]) {
        %orig(NO);
        return;
    }
    %orig(enable);
}

%end

static void KyoTokRefreshActiveRightRailsSoon(void) {
    if (![KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) return;
    KyoTokNotifyFeedRailInteraction();
    double delays[4] = { 0.01, 0.05, 0.14, 0.30 };
    for (int i = 0; i < 4; i++) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delays[i] * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            for (TTKFeedInteractionViewElement *el in [KyoTokActiveHUDElements() allObjects]) {
                if ([el isKindOfClass:objc_getClass("TTKFeedInteractionRightContainerElement")] &&
                    [el respondsToSelector:@selector(viewIfLoaded)]) {
                    KyoTokStyleFeedRightRailView([el viewIfLoaded]);
                }
            }
        });
    }
}

%hook TTKFeedInteractionLikeManager

- (void)onLikeButtonClicked {
    BOOL wasLiked = NO;
    if ([self respondsToSelector:@selector(model)]) {
        id aweme = [self model];
        if ([aweme respondsToSelector:@selector(userDigged)]) {
            wasLiked = [aweme userDigged];
        }
    }
    if (!KyoTokShouldConfirmLikeForManager(self)) {
        %orig;
        if (!wasLiked) [KyoTokSettings postPetEvent:@"like"];
        return;
    }
    __weak typeof(self) weakSelf = self;
    KyoTokPresentLikeConfirmation(^{
        TTKFeedInteractionLikeManager *strongSelf = weakSelf;
        if (strongSelf) [strongSelf onLikeButtonClicked];
    });
}

- (void)onLikeButtonClickedWithEnterMethod:(id)method {
    BOOL wasLiked = NO;
    if ([self respondsToSelector:@selector(model)]) {
        id aweme = [self model];
        if ([aweme respondsToSelector:@selector(userDigged)]) {
            wasLiked = [aweme userDigged];
        }
    }
    if (!KyoTokShouldConfirmLikeForManager(self)) {
        %orig(method);
        if (!wasLiked) [KyoTokSettings postPetEvent:@"like"];
        return;
    }
    __weak typeof(self) weakSelf = self;
    KyoTokPresentLikeConfirmation(^{
        TTKFeedInteractionLikeManager *strongSelf = weakSelf;
        if (strongSelf) [strongSelf onLikeButtonClickedWithEnterMethod:method];
    });
}

- (void)onVideoPlayerViewDoubleClicked:(CGPoint)point inView:(id)view {
    BOOL wasLiked = NO;
    if ([self respondsToSelector:@selector(model)]) {
        id aweme = [self model];
        if ([aweme respondsToSelector:@selector(userDigged)]) {
            wasLiked = [aweme userDigged];
        }
    }
    if (!KyoTokShouldConfirmLikeForManager(self)) {
        %orig(point, view);
        if (!wasLiked) [KyoTokSettings postPetEvent:@"like"];
        return;
    }
    __weak typeof(self) weakSelf = self;
    KyoTokPresentLikeConfirmation(^{
        TTKFeedInteractionLikeManager *strongSelf = weakSelf;
        if (strongSelf) [strongSelf onVideoPlayerViewDoubleClicked:point inView:view];
    });
}

%end

%hook AWEPlayInteractionUserAvatarElement

- (void)onFollowViewClicked:(id)sender {
    BOOL canNotify = ([self respondsToSelector:@selector(canFollowAuthor)] ? [self canFollowAuthor] : YES);
    if (canNotify && [self respondsToSelector:@selector(viewModel)]) {
        AWEPlayInteractionUserAvatarElementViewModel *vm = [self viewModel];
        if ([vm respondsToSelector:@selector(followStatus)] && [vm followStatus] != 0) {
            canNotify = NO;
        }
    }
    if (KyoTokBypassFollowConfirm || ![KyoTokSettings boolForKey:@"confirm_follow"]) {
        %orig(sender);
        if (canNotify) [KyoTokSettings postPetEvent:@"follow"];
        return;
    }
    if (!canNotify) {
        %orig(sender);
        return;
    }
    NSString *name = [self respondsToSelector:@selector(authorDisplayName)] ? [self authorDisplayName] : nil;
    __weak typeof(self) weakSelf = self;
    KyoTokPresentFollowConfirmation(name, ^{
        AWEPlayInteractionUserAvatarElement *strongSelf = weakSelf;
        if (strongSelf) [strongSelf onFollowViewClicked:sender];
    });
}

%end

%hook AWEPlayInteractionUserAvatarElementViewModel

- (void)onFollowViewClicked:(id)sender {
    BOOL isNewFollow = !([self respondsToSelector:@selector(followStatus)] && [self followStatus] != 0);
    if (KyoTokBypassFollowConfirm || ![KyoTokSettings boolForKey:@"confirm_follow"]) {
        %orig(sender);
        if (isNewFollow) [KyoTokSettings postPetEvent:@"follow"];
        return;
    }
    if (!isNewFollow) {
        %orig(sender);
        return;
    }
    __weak typeof(self) weakSelf = self;
    KyoTokPresentFollowConfirmation(nil, ^{
        AWEPlayInteractionUserAvatarElementViewModel *strongSelf = weakSelf;
        if (strongSelf) [strongSelf onFollowViewClicked:sender];
    });
}

%end

%hook TTKPlayInteractionLikeElement

- (void)updateWithModel:(id)model {
    %orig(model);
    if (model) {
        [KyoTokElementModelMap() setObject:model forKey:self];
    } else {
        [KyoTokElementModelMap() removeObjectForKey:self];
    }
    if ([model respondsToSelector:@selector(statistics)]) {
        AWEAwemeStatisticsModel *stats = [model statistics];
        if ([stats respondsToSelector:@selector(diggCount)]) {
            KyoTokScheduleExactCountPatch(self, [stats diggCount]);
        }
    }
}

- (void)containerWillDisplay {
    %orig;
    id model = [KyoTokElementModelMap() objectForKey:self];
    if ([model respondsToSelector:@selector(statistics)]) {
        AWEAwemeStatisticsModel *stats = [model statistics];
        if ([stats respondsToSelector:@selector(diggCount)]) {
            KyoTokScheduleExactCountPatch(self, [stats diggCount]);
        }
    }
}

- (void)enableFeedButtonHDR:(BOOL)enable {
    if ([KyoTokSettings boolForKey:@"anti_hdr"]) {
        %orig(NO);
        return;
    }
    %orig(enable);
}

%end

%hook AWEPlayInteractionCommentElement

- (void)updateWithModel:(id)model {
    %orig(model);
    if (model) {
        [KyoTokElementModelMap() setObject:model forKey:self];
    } else {
        [KyoTokElementModelMap() removeObjectForKey:self];
    }
    if ([model respondsToSelector:@selector(statistics)]) {
        AWEAwemeStatisticsModel *stats = [model statistics];
        if ([stats respondsToSelector:@selector(commentCount)]) {
            KyoTokScheduleExactCountPatch(self, [stats commentCount]);
        }
    }
}

- (void)updateCommentCount {
    %orig;
    id model = [KyoTokElementModelMap() objectForKey:self];
    if ([model respondsToSelector:@selector(statistics)]) {
        AWEAwemeStatisticsModel *stats = [model statistics];
        if ([stats respondsToSelector:@selector(commentCount)]) {
            KyoTokScheduleExactCountPatch(self, [stats commentCount]);
        }
    }
}

- (id)p_truncatedText:(NSString *)text maxLength:(NSInteger)maxLength {
    if ([KyoTokSettings boolForKey:@"full_numbers"] && [text isKindOfClass:[NSString class]] && text.length > 0) {
        unichar first = [text characterAtIndex:0];
        if (first >= '0' && first <= '9') {
            return text;
        }
    }
    return %orig(text, maxLength);
}

%end

%hook TTKPlayInteractionFavoriteElement

- (void)updateWithModel:(id)model {
    %orig(model);
    if (model) {
        [KyoTokElementModelMap() setObject:model forKey:self];
    } else {
        [KyoTokElementModelMap() removeObjectForKey:self];
    }
    if ([model respondsToSelector:@selector(statistics)]) {
        AWEAwemeStatisticsModel *stats = [model statistics];
        if ([stats respondsToSelector:@selector(favoriteCount)]) {
            KyoTokScheduleExactCountPatch(self, [stats favoriteCount]);
        }
    }
}

- (void)updateFavoriteCount {
    %orig;
    id model = [KyoTokElementModelMap() objectForKey:self];
    if ([model respondsToSelector:@selector(statistics)]) {
        AWEAwemeStatisticsModel *stats = [model statistics];
        if ([stats respondsToSelector:@selector(favoriteCount)]) {
            KyoTokScheduleExactCountPatch(self, [stats favoriteCount]);
        }
    }
    KyoTokRefreshActiveRightRailsSoon();
}

- (void)playFavoriteAnimation {
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) {
        [self setIconToFavorite];
        UIView *btn = [self respondsToSelector:@selector(favoriteButton)] ? [self favoriteButton] : nil;
        if (!btn && [self respondsToSelector:@selector(viewIfLoaded)]) btn = [self viewIfLoaded];
        if (btn) KyoTokTriggerFeedButtonState(btn, YES, YES, YES);
        return;
    }
    %orig;
}

- (void)playUnfavoriteAnimation {
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) {
        [self setIconToUnfavorite];
        UIView *btn = [self respondsToSelector:@selector(favoriteButton)] ? [self favoriteButton] : nil;
        if (!btn && [self respondsToSelector:@selector(viewIfLoaded)]) btn = [self viewIfLoaded];
        if (btn) KyoTokTriggerFeedButtonState(btn, NO, YES, YES);
        return;
    }
    %orig;
}

- (void)playNativeFavoriteAnimation:(BOOL)favorited {
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) {
        if (favorited) {
            [self setIconToFavorite];
        } else {
            [self setIconToUnfavorite];
        }
        UIView *btn = [self respondsToSelector:@selector(favoriteButton)] ? [self favoriteButton] : nil;
        if (!btn && [self respondsToSelector:@selector(viewIfLoaded)]) btn = [self viewIfLoaded];
        if (btn) KyoTokTriggerFeedButtonState(btn, favorited, YES, YES);
        return;
    }
    %orig(favorited);
}

- (void)setIconToFavorite {
    %orig;
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) {
        UIView *btn = [self respondsToSelector:@selector(favoriteButton)] ? [self favoriteButton] : nil;
        if (btn) KyoTokTriggerFeedButtonState(btn, YES, YES, NO);
    }
}

- (void)setIconToUnfavorite {
    %orig;
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) {
        UIView *btn = [self respondsToSelector:@selector(favoriteButton)] ? [self favoriteButton] : nil;
        if (btn) KyoTokTriggerFeedButtonState(btn, NO, YES, NO);
    }
}

%end

%hook TTKFavoriteAnimationNativeView

- (void)playFavoriteAnimationWithCompletion:(void (^)(void))completion {
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) {
        self.hidden = YES;
        self.alpha = 0.0;
        if (completion) completion();
        return;
    }
    %orig(completion);
}

- (void)playUnfavoriteAnimationWithCompletion:(void (^)(void))completion {
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) {
        self.hidden = YES;
        self.alpha = 0.0;
        if (completion) completion();
        return;
    }
    %orig(completion);
}

%end

static void KyoTokFinishLikeHelper(TTKLikeAnimationHelper *helper, UIView *candidate, BOOL liked) {
    UIView *target = candidate ?: ([helper respondsToSelector:@selector(iconView)] ? [helper iconView] : nil);
    if (!target && [helper respondsToSelector:@selector(targetView)]) target = [helper targetView];
    if (target) {
        KyoTokTriggerFeedButtonState(target, liked, NO, YES);
    }
    id<TTKLikeAnimationHelperDelegate> del = [helper respondsToSelector:@selector(delegate)] ? [helper delegate] : nil;
    if (liked) {
        if ([del respondsToSelector:@selector(likeAnimationHelperWillPlayLikeAnimation:)]) {
            [del likeAnimationHelperWillPlayLikeAnimation:helper];
        }
        if ([del respondsToSelector:@selector(likeAnimationHelperDidPlayLikeAnimation:)]) {
            [del likeAnimationHelperDidPlayLikeAnimation:helper];
        }
    } else {
        if ([del respondsToSelector:@selector(likeAnimationHelperWillPlayDisLikeAnimation:)]) {
            [del likeAnimationHelperWillPlayDisLikeAnimation:helper];
        }
        if ([del respondsToSelector:@selector(likeAnimationHelperDidPlayDisLikeAnimation:)]) {
            [del likeAnimationHelperDidPlayDisLikeAnimation:helper];
        }
    }
}

%hook TTKLikeAnimationHelper

- (void)playLikeAnimationWithIconView:(UIView *)iconView {
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) {
        KyoTokFinishLikeHelper(self, iconView, YES);
        return;
    }
    %orig(iconView);
}

- (void)playDislikeAnimationWithIconView:(UIView *)iconView {
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) {
        KyoTokFinishLikeHelper(self, iconView, NO);
        return;
    }
    %orig(iconView);
}

- (void)playLikeAnimation {
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) {
        KyoTokFinishLikeHelper(self, nil, YES);
        return;
    }
    %orig;
}

- (void)playDislikeAnimation {
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) {
        KyoTokFinishLikeHelper(self, nil, NO);
        return;
    }
    %orig;
}

- (void)playWiggleAnimationWithIconView:(UIView *)iconView {
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) {
        return;
    }
    %orig(iconView);
}

%end

%hook TTKLikeAnimationNativeView

- (void)playLikeAnimationWithCompletion:(void (^)(void))completion {
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) {
        self.hidden = YES;
        self.alpha = 0.0;
        if (self.superview) {
            KyoTokTriggerFeedButtonState(self.superview, YES, NO, YES);
        }
        if (completion) completion();
        return;
    }
    %orig(completion);
}

- (void)playUnLikeAnimationWithCompletion:(void (^)(void))completion {
    if ([KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_rail"]) {
        self.hidden = YES;
        self.alpha = 0.0;
        if (self.superview) {
            KyoTokTriggerFeedButtonState(self.superview, NO, NO, YES);
        }
        if (completion) completion();
        return;
    }
    %orig(completion);
}

%end

%hook AWEPlayInteractionShareElement

- (void)updateWithModel:(id)model {
    %orig(model);
    if (model) {
        [KyoTokElementModelMap() setObject:model forKey:self];
    } else {
        [KyoTokElementModelMap() removeObjectForKey:self];
    }
    if ([model respondsToSelector:@selector(statistics)]) {
        AWEAwemeStatisticsModel *stats = [model statistics];
        if ([stats respondsToSelector:@selector(shareCount)]) {
            KyoTokScheduleExactCountPatch(self, [stats shareCount]);
        }
    }
}

- (void)updateShareButton {
    %orig;
    id model = [KyoTokElementModelMap() objectForKey:self];
    if ([model respondsToSelector:@selector(statistics)]) {
        AWEAwemeStatisticsModel *stats = [model statistics];
        if ([stats respondsToSelector:@selector(shareCount)]) {
            KyoTokScheduleExactCountPatch(self, [stats shareCount]);
        }
    }
}

%end

#pragma mark - Confirm Repost at Publish

static const char KyoTokConfirmedRepostKey;

%hook TTKUpvoteDataController

- (void)publishUpvoteWithModel:(TTKUpvoteDataControllerPublishModel *)model {
    BOOL approved = [objc_getAssociatedObject(model, &KyoTokConfirmedRepostKey) boolValue];
    if (approved) objc_setAssociatedObject(model, &KyoTokConfirmedRepostKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (approved || KyoTokBypassRepostConfirm || ![KyoTokSettings boolForKey:@"confirm_repost"] ||
        ![[model awemeModel] itemID].length || [model isAddText]) {
        %orig(model);
        return;
    }
    NSString *itemID = [[[model awemeModel] itemID] copy];
    KyoTokPresentRepostConfirmation(model, ^{
        if ([itemID isEqualToString:[self awemeId]] && [itemID isEqualToString:[[model awemeModel] itemID]]) {
            [self publishUpvoteWithModel:model];
        } else {
            KyoTokCancelRepost(model);
        }
    });
}

%end

%hook TTKRepostPublisher

- (void)publishWithModel:(id)model {
    if (![model isKindOfClass:%c(TTKUpvoteDataControllerPublishModel)]) {
        %orig(model);
        return;
    }
    TTKUpvoteDataControllerPublishModel *post = model;
    if (KyoTokBypassRepostConfirm || ![KyoTokSettings boolForKey:@"confirm_repost"] || ![[post awemeModel] itemID].length ||
        [post isAddText]) {
        if (KyoTokBypassRepostConfirm) {
            objc_setAssociatedObject(post, &KyoTokConfirmedRepostKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        %orig(model);
        return;
    }
    KyoTokPresentRepostConfirmation(post, ^{ [self publishWithModel:post]; });
}

%end

%hook AWEAwemeModel

- (NSArray *)i18nAnchors {
    NSArray *orig = %orig;
    if (KyoTokReadingShopTraits || ![KyoTokSettings boolForKey:@"hide_shop_promo"] || ![orig isKindOfClass:[NSArray class]] || orig.count == 0) {
        return orig;
    }
    NSMutableArray *kept = [NSMutableArray arrayWithCapacity:orig.count];
    for (id a in orig) {
        if (!KyoTokAnchorIsShopOrPromo(a)) {
            [kept addObject:a];
        }
    }
    return kept.count == orig.count ? orig : [kept copy];
}

- (id)productData {
    if (!KyoTokReadingShopTraits && [KyoTokSettings boolForKey:@"hide_shop_promo"]) return nil;
    return %orig;
}

- (id)productInfo {
    if (!KyoTokReadingShopTraits && [KyoTokSettings boolForKey:@"hide_shop_promo"]) return nil;
    return %orig;
}

- (id)ecPromotionDealInfo {
    if (!KyoTokReadingShopTraits && [KyoTokSettings boolForKey:@"hide_shop_promo"]) return nil;
    return %orig;
}

- (id)ecContentSellingPoint {
    if (!KyoTokReadingShopTraits && [KyoTokSettings boolForKey:@"hide_shop_promo"]) return nil;
    return %orig;
}

- (id)ecImageProductListMap {
    if (!KyoTokReadingShopTraits && [KyoTokSettings boolForKey:@"hide_shop_promo"]) return nil;
    return %orig;
}

- (id)promoteTagInfo {
    if (!KyoTokReadingShopTraits && [KyoTokSettings boolForKey:@"hide_shop_promo"]) return nil;
    return %orig;
}

- (id)boostTagInfo {
    if (!KyoTokReadingShopTraits && [KyoTokSettings boolForKey:@"hide_shop_promo"]) return nil;
    return %orig;
}

- (id)surveyInfo {
    if (!KyoTokReadingShopTraits && [KyoTokSettings boolForKey:@"hide_shop_promo"]) return nil;
    return %orig;
}

- (id)realSurveyInfo {
    if (!KyoTokReadingShopTraits && [KyoTokSettings boolForKey:@"hide_shop_promo"]) return nil;
    return %orig;
}

- (id)onboardingSurvey {
    if (!KyoTokReadingShopTraits && [KyoTokSettings boolForKey:@"hide_shop_promo"]) return nil;
    return %orig;
}

- (id)personalizedOnboardingSurvey {
    if (!KyoTokReadingShopTraits && [KyoTokSettings boolForKey:@"hide_shop_promo"]) return nil;
    return %orig;
}

- (BOOL)canAwesomeSplashShow {
    if (!KyoTokReadingAdTraits && [KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig;
}

%end

%hook AWEPlayInteractionAnchorElement

- (void)updateWithModel:(id)model {
    if (model) {
        [KyoTokElementModelMap() setObject:model forKey:self];
    } else {
        [KyoTokElementModelMap() removeObjectForKey:self];
    }
    BOOL hasView = [self respondsToSelector:@selector(viewIfLoaded)];
    if (hasView) KyoTokSetPromoHidden([self viewIfLoaded], NO);
    %orig(model);
    if (hasView && [KyoTokSettings boolForKey:@"hide_shop_promo"] && KyoTokModelHasShopAnchor(model)) {
        NSArray *anchors = [model respondsToSelector:@selector(i18nAnchors)] ? [(AWEAwemeModel *)model i18nAnchors] : nil;
        KyoTokSetPromoHidden([self viewIfLoaded], anchors.count == 0);
    }
}

- (BOOL)shouldShowAnchorView {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) {
        id model = [KyoTokElementModelMap() objectForKey:self];
        if (model) {
            NSArray *anchors = [model respondsToSelector:@selector(i18nAnchors)] ? [(AWEAwemeModel *)model i18nAnchors] : nil;
            if (anchors.count == 0) return NO;
        }
    }
    return %orig;
}

- (BOOL)shouldShowAnchorViewWithoutCondition {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) {
        id model = [KyoTokElementModelMap() objectForKey:self];
        if (model) {
            NSArray *anchors = [model respondsToSelector:@selector(i18nAnchors)] ? [(AWEAwemeModel *)model i18nAnchors] : nil;
            if (anchors.count == 0) return NO;
        }
    }
    return %orig;
}

%end

%hook TTKECPlayInteractionEcAddProductElement

- (void)_showButtonWithAnimation {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return;
    %orig;
}

- (void)updateWithModel:(id)model {
    %orig(model);
    BOOL hide = [KyoTokSettings boolForKey:@"hide_shop_promo"];
    if ([self respondsToSelector:@selector(viewIfLoaded)]) KyoTokSetPromoHidden([self viewIfLoaded], hide);
    if ([self respondsToSelector:@selector(addProductButton)]) KyoTokSetPromoHidden([self addProductButton], hide);
}

- (void)containerDidFullyDisplayWithReason:(NSInteger)reason {
    %orig(reason);
    BOOL hide = [KyoTokSettings boolForKey:@"hide_shop_promo"];
    if ([self respondsToSelector:@selector(viewIfLoaded)]) KyoTokSetPromoHidden([self viewIfLoaded], hide);
    if ([self respondsToSelector:@selector(addProductButton)]) KyoTokSetPromoHidden([self addProductButton], hide);
}

%end

%hook TTKPlayInteractionProductTileElement

- (void)showProductTileWithAnimate:(BOOL)animate {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return;
    %orig(animate);
}

- (void)addAdFeedProductTileIfNeeded {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return;
    %orig;
}

- (CGSize)feedProductTileViewSize {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return CGSizeZero;
    return %orig;
}

- (void)updateWithModel:(id)model {
    %orig(model);
    BOOL hide = [KyoTokSettings boolForKey:@"hide_shop_promo"];
    if ([self respondsToSelector:@selector(viewIfLoaded)]) KyoTokSetPromoHidden([self viewIfLoaded], hide);
    if ([self respondsToSelector:@selector(productTileView)]) KyoTokSetPromoHidden([self productTileView], hide);
}

%end

%hook AWEPlayInteractionPromotedTagElement

- (void)updateWithModel:(id)model {
    %orig(model);
    BOOL hide = [KyoTokSettings boolForKey:@"hide_shop_promo"];
    if ([self respondsToSelector:@selector(viewIfLoaded)]) KyoTokSetPromoHidden([self viewIfLoaded], hide);
    if ([self respondsToSelector:@selector(promotedLabel)]) KyoTokSetPromoHidden([self promotedLabel], hide);
}

%end

%hook TTKPlayInteractionAdRecommendTagsElement

- (void)updateWithModel:(id)model {
    %orig(model);
    BOOL hide = [KyoTokSettings boolForKey:@"hide_shop_promo"];
    if ([self respondsToSelector:@selector(viewIfLoaded)]) KyoTokSetPromoHidden([self viewIfLoaded], hide);
    if ([self respondsToSelector:@selector(tagView)]) KyoTokSetPromoHidden([self tagView], hide);
}

- (void)containerWillDisplay {
    %orig;
    BOOL hide = [KyoTokSettings boolForKey:@"hide_shop_promo"];
    if ([self respondsToSelector:@selector(viewIfLoaded)]) KyoTokSetPromoHidden([self viewIfLoaded], hide);
    if ([self respondsToSelector:@selector(tagView)]) KyoTokSetPromoHidden([self tagView], hide);
}

%end

%hook AWEPlayInteractionCommercePlayableTagElement

- (void)updateWithModel:(id)model {
    %orig(model);
    if ([self respondsToSelector:@selector(viewIfLoaded)]) {
        KyoTokSetPromoHidden([self viewIfLoaded], [KyoTokSettings boolForKey:@"hide_shop_promo"]);
    }
}

%end

%hook TIKTOKFeedSurveyViewController

- (void)showSurveyWhileDisplaying:(BOOL)displaying {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return;
    %orig(displaying);
}

- (void)showWithDisplaying:(BOOL)displaying {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return;
    %orig(displaying);
}

- (void)showPopup {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return;
    %orig;
}

- (void)showForcingCellInView:(id)view {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return;
    %orig(view);
}

- (void)showGreyCardInView:(id)view preferRect:(CGRect)rect hideInteractionBlock:(id)block {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return;
    %orig(view, rect, block);
}

%end

%hook TTKFeedSurveyViewController

- (void)showSurveyWhileDisplaying:(BOOL)displaying {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return;
    %orig(displaying);
}

- (void)showWithDisplaying:(BOOL)displaying {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return;
    %orig(displaying);
}

- (void)showForcingCellInView:(UIView *)view {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return;
    %orig(view);
}

%end

%hook TTKFeedSurveyPopupSheetViewController

- (void)showSurveyWhileDisplaying:(BOOL)displaying {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return;
    %orig(displaying);
}

- (void)showWithDisplaying:(BOOL)displaying {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return;
    %orig(displaying);
}

%end

%hook TTKMallTabRelatedUserInfo

- (BOOL)enableMallTab {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return NO;
    return %orig;
}

%end

%hook TTKFeedSurveyElement

- (void)updateWithModel:(id)model {
    %orig(model);
    BOOL hide = [KyoTokSettings boolForKey:@"hide_shop_promo"];
    if ([self respondsToSelector:@selector(viewIfLoaded)]) KyoTokSetPromoHidden([self viewIfLoaded], hide);
    if ([self respondsToSelector:@selector(surveyContainerView)]) KyoTokSetPromoHidden([self surveyContainerView], hide);
}

%end

%hook TTKFeedSurveyBannerElement

- (BOOL)shouldShowBottomBanner:(id)model {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return NO;
    return %orig(model);
}

%end

%hook TTKFeedSurveyButtonElement

- (BOOL)canShow {
    if ([KyoTokSettings boolForKey:@"hide_shop_promo"]) return NO;
    return %orig;
}

%end

%end

%group TopviewPreloadHooks

%hook KyoTokTopviewPlayerPreloadManager

- (BOOL)isTopviewPlayerPreloaded {
    if ([KyoTokSettings boolForKey:@"adblock"]) return NO;
    return %orig;
}

- (id)preloadedAweme {
    if ([KyoTokSettings boolForKey:@"adblock"]) return nil;
    return %orig;
}

- (void)preloadSplashPlay {
    if ([KyoTokSettings boolForKey:@"adblock"]) return;
    %orig;
}

- (void)playPreloadPlayerWith:(id)arg {
    if ([KyoTokSettings boolForKey:@"adblock"]) return;
    %orig(arg);
}

%end

%end


void KyoTokInitFeedHooks(void) {
    %init(FeedHooks);
    Class topviewPreloadCls = objc_getClass("_TtC18TikTokCommerceImpl27TopviewPlayerPreloadManager");
    if (topviewPreloadCls) {
        %init(TopviewPreloadHooks, KyoTokTopviewPlayerPreloadManager = topviewPreloadCls);
    }
}
