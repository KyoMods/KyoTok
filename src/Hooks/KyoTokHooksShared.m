#import "KyoTokHooksPrivate.h"

const CGFloat KyoTokOLEDBarAlpha = 0.28;
const CGFloat KyoTokOLEDHUDAlpha = 0.42;
BOOL KyoTokSettingOLEDAlpha = NO;
BOOL KyoTokBypassRepostConfirm = NO;
static NSUInteger KyoTokRefreshGeneration = 0;

void KyoTokWeakAdd(NSHashTable *table, id obj) {
    if (!table || !obj) return;
    @synchronized(table) {
        [table addObject:obj];
    }
}

NSArray *KyoTokWeakAll(NSHashTable *table) {
    if (!table) return @[];
    @synchronized(table) {
        return [table allObjects] ?: @[];
    }
}

NSHashTable<AWEAwemeBaseViewController *> *KyoTokActiveFeedControllers(void) {
    static NSHashTable<AWEAwemeBaseViewController *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<TTKTabBar *> *KyoTokActiveTabBars(void) {
    static NSHashTable<TTKTabBar *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}


NSHashTable<TTKTabBarController *> *KyoTokActiveTabBarControllers(void) {
    static NSHashTable<TTKTabBarController *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<AWEFeedContainerViewController *> *KyoTokActiveFeedContainers(void) {
    static NSHashTable<AWEFeedContainerViewController *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<TTKFeedInteractionViewElement *> *KyoTokActiveHUDElements(void) {
    static NSHashTable<TTKFeedInteractionViewElement *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSMapTable<id, id> *KyoTokElementModelMap(void) {
    static NSMapTable<id, id> *map;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        map = [NSMapTable weakToWeakObjectsMapTable];
    });
    return map;
}

NSMapTable<AWEFeedVideoButton *, NSNumber *> *KyoTokVideoButtonNumbers(void) {
    static NSMapTable<AWEFeedVideoButton *, NSNumber *> *map;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        map = [NSMapTable weakToStrongObjectsMapTable];
    });
    return map;
}

NSHashTable<AWENewFeedTableViewController *> *KyoTokActiveFeedTables(void) {
    static NSHashTable<AWENewFeedTableViewController *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<AWEHotListDataController *> *KyoTokActiveDataControllers(void) {
    static NSHashTable<AWEHotListDataController *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<id> *KyoTokActiveSecondaryFeedControllers(void) {
    static NSHashTable<id> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<TTVideoEngine *> *KyoTokActiveVideoEngines(void) {
    static NSHashTable<TTVideoEngine *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<TTKMediaVideoPlayerController *> *KyoTokActiveMediaControllers(void) {
    static NSHashTable<TTKMediaVideoPlayerController *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<TTKMediaPlayerRuntime *> *KyoTokActivePlayerRuntimes(void) {
    static NSHashTable<TTKMediaPlayerRuntime *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<TTKMediaPlayerEngineComponent *> *KyoTokActiveEngineComponents(void) {
    static NSHashTable<TTKMediaPlayerEngineComponent *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<TTKMainPlayer *> *KyoTokActiveMainPlayers(void) {
    static NSHashTable<TTKMainPlayer *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<TTKMainOwnPlayer *> *KyoTokActiveMainOwnPlayers(void) {
    static NSHashTable<TTKMainOwnPlayer *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<IESOwnPlayerWrapper *> *KyoTokActiveOwnWrappers(void) {
    static NSHashTable<IESOwnPlayerWrapper *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<TTKFeedInteractionPlayerContainerElement *> *KyoTokActivePlayerContainers(void) {
    static NSHashTable<TTKFeedInteractionPlayerContainerElement *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<TIMOConversationsDataSource *> *KyoTokActiveConversationSources(void) {
    static NSHashTable<TIMOConversationsDataSource *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<TIMOConversation *> *KyoTokActiveConversations(void) {
    static NSHashTable<TIMOConversation *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<AWEIMUserMessageCellView *> *KyoTokActiveChatCells(void) {
    static NSHashTable<AWEIMUserMessageCellView *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

NSHashTable<UICollectionViewCell *> *KyoTokActiveCoverCells(void) {
    static NSHashTable<UICollectionViewCell *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}


UIViewController *KyoTokTopHostViewController(void) {
    UIWindow *targetWindow = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        UIWindowScene *ws = (UIWindowScene *)scene;
        for (UIWindow *window in ws.windows) {
            if (window.hidden || !window.rootViewController) continue;
            NSString *rootName = NSStringFromClass([window.rootViewController class]);
            if ([rootName isEqualToString:@"KyoTokOverlayController"]) continue;
            if (window.isKeyWindow) {
                targetWindow = window;
                break;
            }
            if (!targetWindow) {
                targetWindow = window;
            }
        }
        if (targetWindow && targetWindow.isKeyWindow) break;
    }
    UIViewController *top = targetWindow.rootViewController;
    while (top.presentedViewController && !top.presentedViewController.isBeingDismissed) {
        top = top.presentedViewController;
    }
    return top;
}

AWENewFeedTableViewController *KyoTokCurrentFeedTableController(void) {
    NSArray<AWENewFeedTableViewController *> *tables = KyoTokWeakAll(KyoTokActiveFeedTables());
    for (AWENewFeedTableViewController *vc in tables) {
        if (vc.isViewLoaded && vc.view.window != nil &&
            [vc respondsToSelector:@selector(isCurrentFeedVCEqualsSelf)] &&
            [vc isCurrentFeedVCEqualsSelf]) {
            return vc;
        }
    }
    for (AWENewFeedTableViewController *vc in tables) {
        if (vc.isViewLoaded && vc.view.window != nil) {
            return vc;
        }
    }
    return nil;
}


NSString *KyoTokFormatExactNumber(NSInteger number) {
    static NSNumberFormatter *formatter;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        formatter = [NSNumberFormatter new];
        formatter.numberStyle = NSNumberFormatterDecimalStyle;
        formatter.usesGroupingSeparator = YES;
        formatter.groupingSeparator = @" ";
        formatter.groupingSize = 3;
    });
    @synchronized(formatter) {
        return [formatter stringFromNumber:@(number)] ?: [NSString stringWithFormat:@"%ld", (long)number];
    }
}

NSString *KyoTokFormatExactTimestamp(double timestamp) {
    if (timestamp <= 0.0) return nil;
    double seconds = (timestamp > 1e11) ? (timestamp / 1000.0) : timestamp;
    if (seconds < 978307200.0) return nil;
    static NSDateFormatter *formatter;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        formatter = [NSDateFormatter new];
        formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        formatter.dateFormat = @"dd.MM.yyyy HH:mm";
    });
    NSDate *date = [NSDate dateWithTimeIntervalSince1970:seconds];
    @synchronized(formatter) {
        return [formatter stringFromDate:date];
    }
}


static CFTimeInterval KyoTokLastSwipeHapticTime = 0.0;

void KyoTokTriggerSwipeHapticIfEnabled(void) {
    if (![KyoTokSettings boolForKey:@"exp_slide_haptic"]) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - KyoTokLastSwipeHapticTime < 0.25) return;
    KyoTokLastSwipeHapticTime = now;
    UIImpactFeedbackGenerator *gen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleSoft];
    [gen impactOccurredWithIntensity:0.60];
}

void KyoTokTriggerTabHapticIfEnabled(void) {
    if (![KyoTokSettings boolForKey:@"exp_slide_haptic"]) return;
    UISelectionFeedbackGenerator *gen = [UISelectionFeedbackGenerator new];
    [gen selectionChanged];
}


BOOL KyoTokLooksLikeAbbreviatedCount(NSString *text) {
    if (![text isKindOfClass:[NSString class]]) return NO;
    if (text.length < 2 || text.length > 18) return NO;
    unichar first = [text characterAtIndex:0];
    if (first < '0' || first > '9') return NO;
    NSCharacterSet *letters = [NSCharacterSet letterCharacterSet];
    return [text rangeOfCharacterFromSet:letters].location != NSNotFound;
}


void KyoTokApplyLiveVisualSettings(void) {
    BOOL cleanFeed = [KyoTokSettings boolForKey:@"clean_feed"];
    for (AWEAwemeBaseViewController *vc in KyoTokWeakAll(KyoTokActiveFeedControllers())) {
        if ([vc respondsToSelector:@selector(hideInteractionViews:)]) {
            [vc hideInteractionViews:cleanFeed];
        }
    }

    BOOL oledDim = [KyoTokSettings boolForKey:@"oled_dim"];
    for (TTKTabBarController *tabVC in KyoTokWeakAll(KyoTokActiveTabBarControllers())) {
        KyoTokApplyOLEDToTabBarController(tabVC, oledDim);
    }
    KyoTokSettingOLEDAlpha = YES;
    for (TTKTabBar *tabBar in KyoTokWeakAll(KyoTokActiveTabBars())) {
        if (tabBar.alpha > 0.05) {
            if (!oledDim || KyoTokHasDimmedAncestor(tabBar)) {
                tabBar.alpha = 1.0;
            } else {
                tabBar.alpha = KyoTokOLEDBarAlpha;
            }
        }
    }
    KyoTokSettingOLEDAlpha = NO;
    for (AWEFeedContainerViewController *container in KyoTokWeakAll(KyoTokActiveFeedContainers())) {
        KyoTokApplyOLEDToContainer(container, oledDim);
    }
    KyoTokApplyOLEDToAllHUDElements(oledDim);

    BOOL roundedCovers = [KyoTokSettings boolForKey:@"rounded_covers"];
    for (UICollectionViewCell *cell in KyoTokWeakAll(KyoTokActiveCoverCells())) {
        KyoTokApplyRoundedCoverToCell(cell, roundedCovers);
    }

    KyoTokApplyLiveAvatarShapes();
    KyoTokApplyLiveNickGradients();
    KyoTokApplyLiveVisualStreaks();

    for (AWEIMUserMessageCellView *chatCell in KyoTokWeakAll(KyoTokActiveChatCells())) {
        KyoTokUpdateChatTimestampForCell(chatCell);
    }
}


void KyoTokPerformFeedRefresh(BOOL fullNetworkRefresh, NSString *toastText) {
    for (AWEHotListDataController *dc in KyoTokWeakAll(KyoTokActiveDataControllers())) {
        if ([dc respondsToSelector:@selector(dataSource)] && [dc respondsToSelector:@selector(setDataSource:)]) {
            id current = [dc dataSource];
            id filtered = KyoTokFilterFeedArray(current);
            if (filtered && filtered != current) {
                [dc setDataSource:filtered];
            }
        }
    }
    for (id dc in KyoTokWeakAll(KyoTokActiveSecondaryFeedControllers())) {
        if ([dc respondsToSelector:@selector(dataSource)] && [dc respondsToSelector:@selector(setDataSource:)]) {
            id current = [dc dataSource];
            id filtered = KyoTokFilterFeedArray(current);
            if (filtered && filtered != current) {
                [dc setDataSource:filtered];
            }
        }
    }

    AWENewFeedTableViewController *primary = KyoTokCurrentFeedTableController();
    BOOL didTrigger = NO;
    if (primary) {
        if (fullNetworkRefresh &&
            [primary respondsToSelector:@selector(animatedRefreshWithCompletion:)] &&
            (![primary respondsToSelector:@selector(canRefresh)] || [primary canRefresh])) {
            [primary animatedRefreshWithCompletion:nil];
            didTrigger = YES;
        } else if ([primary respondsToSelector:@selector(reload)]) {
            [primary reload];
            didTrigger = YES;
        }
    }

    if (didTrigger && toastText.length > 0) {
        [KyoTokGlassPanel showToast:toastText];
    }
}

void KyoTokScheduleFeedRefresh(BOOL fullNetworkRefresh, NSString *toastText) {
    NSUInteger gen = ++KyoTokRefreshGeneration;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (gen != KyoTokRefreshGeneration) return;
        KyoTokPerformFeedRefresh(fullNetworkRefresh, toastText);
    });
}

void KyoTokHandleSettingChanged(NSString *changed) {
    BOOL restored = [changed isEqualToString:@"__restore__"];
    if (restored || [changed isEqualToString:@"anti_revoke_dm"] || [changed isEqualToString:@"__reset__"]) {
        KyoTokRefreshAntiRevokeBadges();
    }
    KyoTokApplyLiveVisualSettings();
    if (!changed.length) return;
    if (restored || [changed isEqualToString:@"__reset__"] || [changed isEqualToString:@"hold_speed_enabled"]) {
        KyoTokCancelHoldSpeed();
    }
    if (restored) {
        KyoTokApplyLivePlaybackRate();
        KyoTokApplyLiveVideoEngineSettings();
        if ([KyoTokSettings boolForKey:@"background_play"]) KyoTokEnsureBackgroundAudioSession();
        if (![KyoTokSettings boolForKey:@"mute_on_launch"]) KyoTokDisarmLaunchMute(NO);
        KyoTokApplyTabBarGlassToAll(NO);
        KyoTokRefreshActiveVideoButtons();
        KyoTokScheduleAutoStreakCheck();
        KyoTokScheduleFeedRefresh(YES, nil);
        return;
    }

    if ([changed isEqualToString:@"remember_speed"] ||
        [changed isEqualToString:@"playback_rate"]) {
        KyoTokApplyLivePlaybackRate();
    } else if ([changed isEqualToString:@"background_play"] ||
               [changed isEqualToString:@"fill_screen"]) {
        KyoTokApplyLiveVideoEngineSettings();
        if ([changed isEqualToString:@"background_play"]) {
            KyoTokEnsureBackgroundAudioSession();
        } else {
            KyoTokScheduleFeedRefresh(NO, nil);
        }
    } else if ([changed isEqualToString:@"adblock"] ||
               [changed isEqualToString:@"hide_live"] ||
               [changed isEqualToString:@"hide_shop_promo"] ||
               [changed isEqualToString:@"feed_filters"] ||
               [changed isEqualToString:@"hide_slideshows"] ||
               [changed isEqualToString:@"__reset__"]) {
        if ([changed isEqualToString:@"__reset__"]) {
            KyoTokDisarmLaunchMute(NO);
            KyoTokApplyLivePlaybackRate();
            KyoTokApplyLiveVideoEngineSettings();
            KyoTokApplyLiveNickGradients();
        }
        KyoTokScheduleFeedRefresh(YES, KyoTokL(@"Лента обновлена", @"Feed refreshed"));
    } else if ([changed isEqualToString:@"mute_on_launch"]) {
        if (![KyoTokSettings boolForKey:@"mute_on_launch"] && KyoTokIsLaunchMuteActive()) {
            KyoTokDisarmLaunchMute(NO);
        }
    } else if ([changed isEqualToString:@"hold_speed_rate"]) {
        [KyoTokGlassPanel showToast:[NSString stringWithFormat:KyoTokL(@"Скорость удержания: %.2g×", @"Hold speed: %.2g×"), [KyoTokSettings holdPlaybackRate]]];
    } else if ([changed isEqualToString:@"region_code"]) {
        KyoTokRegionOption *region = [KyoTokSettings activeRegionOverride];
        NSString *msg = region
            ? [NSString stringWithFormat:KyoTokL(@"%@ %@ · обновление ленты", @"%@ %@ · refreshing feed"), region.flag, region.code]
            : KyoTokL(@"Регион по умолчанию · обновление ленты", @"Default region · refreshing feed");
        KyoTokScheduleFeedRefresh(YES, msg);
    } else if ([changed isEqualToString:@"full_numbers"] ||
               [changed isEqualToString:@"exact_dates"]) {
        if ([changed isEqualToString:@"full_numbers"]) {
            KyoTokRefreshActiveVideoButtons();
        }
        KyoTokScheduleFeedRefresh(NO, nil);
    } else if ([changed isEqualToString:@"liquid_glass_tabbar"]) {
        KyoTokApplyTabBarGlassToAll(YES);
        BOOL on = [KyoTokSettings boolForKey:@"liquid_glass_tabbar"];
        [KyoTokGlassPanel showToast:(on ? KyoTokL(@"Liquid Glass включён", @"Liquid Glass enabled")
                                        : KyoTokL(@"Liquid Glass выключен", @"Liquid Glass disabled"))];
    } else if ([changed isEqualToString:@"tabbar_matte_blur"]) {
        KyoTokApplyTabBarGlassToAll(NO);
        [KyoTokGlassPanel showToast:KyoTokL(@"Перезапусти TikTok для мата и блюра", @"Restart TikTok for matte & blur")];
    } else if ([changed isEqualToString:@"auto_streak"]) {
        if ([KyoTokSettings boolForKey:@"auto_streak"]) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                KyoTokRenewStreaksNow(NO);
            });
        }
    } else if ([changed isEqualToString:@"streak_payload"]) {
        [KyoTokGlassPanel showToast:[NSString stringWithFormat:KyoTokL(@"Огонёк: %@", @"Streak: %@"), [KyoTokSettings streakSummary]]];
    } else if ([changed isEqualToString:@"auto_repost_own"] ||
               [changed isEqualToString:@"auto_like_own"]) {
        BOOL on = [KyoTokSettings boolForKey:changed];
        NSString *label = [changed isEqualToString:@"auto_repost_own"]
            ? KyoTokL(@"Авторепост", @"Auto-Repost")
            : KyoTokL(@"Автолайк", @"Auto-Like");
        [KyoTokGlassPanel showToast:[NSString stringWithFormat:@"%@ %@", label,
                                     on ? KyoTokL(@"включён", @"enabled") : KyoTokL(@"выключен", @"disabled")]];
        if (on) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                KyoTokProcessOwnVideosNow(NO);
            });
        }
    } else if ([changed isEqualToString:@"profile_effect"]) {
        KyoTokProfileEffectOption *eff = [KyoTokSettings activeProfileEffectOption];
        [KyoTokGlassPanel showToast:[NSString stringWithFormat:KyoTokL(@"Эффект профиля: %@", @"Profile Effect: %@"), eff.name]];
    } else if ([changed isEqualToString:@"nick_gradient"] ||
               [changed isEqualToString:@"nick_gradient_shimmer"] ||
               [changed isEqualToString:@"nick_gradient_preset"] ||
               [changed isEqualToString:@"nick_gradient_scope"]) {
        KyoTokApplyLiveNickGradients();
        if ([changed isEqualToString:@"nick_gradient_preset"]) {
            KyoTokNickGradientOption *grad = [KyoTokSettings activeNickGradientOption];
            [KyoTokGlassPanel showToast:[NSString stringWithFormat:KyoTokL(@"Градиент: %@", @"Gradient: %@"), grad.name]];
        }
    } else if ([changed isEqualToString:@"visual_streaks"] ||
               [changed isEqualToString:@"visual_streak_days"] ||
               [changed isEqualToString:@"visual_streak_mode"]) {
        KyoTokApplyLiveVisualStreaks();
        if ([changed isEqualToString:@"visual_streak_days"]) {
            [KyoTokGlassPanel showToast:[NSString stringWithFormat:KyoTokL(@"🔥 Визуальные огоньки: %ld дн.", @"🔥 Visual Streaks: %ld days"), (long)[KyoTokSettings visualStreakDays]]];
        }
    } else if ([changed isEqualToString:@"show_disliked_comments"]) {
        BOOL on = [KyoTokSettings boolForKey:@"show_disliked_comments"];
        [KyoTokGlassPanel showToast:(on ? KyoTokL(@"Скрытые комментарии показаны", @"Disliked comments shown")
                                        : KyoTokL(@"Скрытие дизлайкнутых включено", @"Disliked comments hidden"))];
    } else if ([changed isEqualToString:@"comment_search"]) {
        BOOL on = [KyoTokSettings boolForKey:@"comment_search"];
        [KyoTokGlassPanel showToast:(on ? KyoTokL(@"Поиск по комментариям включён", @"Comment search enabled")
                                        : KyoTokL(@"Поиск по комментариям выключен", @"Comment search disabled"))];
    } else if ([changed isEqualToString:@"repost_filter_non_following"] ||
               [changed isEqualToString:@"repost_hide_dm_tag"]) {
        [KyoTokGlassPanel showToast:KyoTokL(@"Перезапусти TikTok для применения", @"Restart TikTok to apply")];
    } else if ([changed isEqualToString:@"lg_tiktok_master"] ||
               [changed isEqualToString:@"lg_side_drawer"] ||
               [changed isEqualToString:@"lg_settings_pages"] ||
               [changed isEqualToString:@"lg_feed_rail"] ||
               [changed isEqualToString:@"exp_glass_panels"] ||
               [changed isEqualToString:@"lg_panels"] ||
               [changed isEqualToString:@"lg_floating_pills"]) {
        [KyoTokGlassPanel showToast:KyoTokL(@"Открой панель заново или перезапусти TikTok", @"Reopen panel or restart TikTok")];
    } else if ([changed hasPrefix:@"tabGlass_"]) {
        KyoTokApplyTabBarGlassToAll(YES);
    } else if ([changed hasPrefix:@"exp_"]) {
        if ([changed isEqualToString:@"exp_slide_haptic"]) {
            KyoTokTriggerSwipeHapticIfEnabled();
        } else {
            [KyoTokGlassPanel showToast:KyoTokL(@"Может потребоваться перезапуск TikTok", @"TikTok restart may be required")];
        }
    }
}

