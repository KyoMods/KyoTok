%config(generator=internal);
#import "KyoTokHooksPrivate.h"

static BOOL KyoTokIsInternalTikTokHost(NSString *host) {
    if (!host.length) return YES;
    NSString *lower = host.lowercaseString;
    NSArray<NSString *> *internalSuffixes = @[
        @"tiktok.com",
        @"tiktokv.com",
        @"tiktokcdn.com",
        @"bytedance.com",
        @"musical.ly",
        @"capcut.com",
        @"byteoversea.com",
    ];
    for (NSString *suffix in internalSuffixes) {
        if ([lower isEqualToString:suffix] || [lower hasSuffix:[@"." stringByAppendingString:suffix]]) {
            return YES;
        }
    }
    return NO;
}

static BOOL KyoTokTryOpenExternalInSafari(id urlOrString) {
    if (![KyoTokSettings boolForKey:@"safari_links"]) return NO;
    NSURL *url = nil;
    if ([urlOrString isKindOfClass:[NSURL class]]) {
        url = (NSURL *)urlOrString;
    } else if ([urlOrString isKindOfClass:[NSString class]]) {
        url = [NSURL URLWithString:(NSString *)urlOrString];
    }
    if (!url) return NO;
    NSString *scheme = url.scheme.lowercaseString;
    if (![scheme isEqualToString:@"http"] && ![scheme isEqualToString:@"https"]) {
        return NO;
    }
    if (KyoTokIsInternalTikTokHost(url.host)) {
        return NO;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
    });
    return YES;
}


#pragma mark - Region Spoof Hooks (Carrier & TikTok Region Services)

%group RegionHooks

%hook CTCarrier

- (NSString *)isoCountryCode {
    KyoTokRegionOption *region = [KyoTokSettings activeRegionOverride];
    if (region) {
        return region.code.lowercaseString;
    }
    return %orig;
}

- (NSString *)mobileCountryCode {
    KyoTokRegionOption *region = [KyoTokSettings activeRegionOverride];
    if (region && region.mcc.length > 0) {
        return region.mcc;
    }
    return %orig;
}

- (NSString *)mobileNetworkCode {
    KyoTokRegionOption *region = [KyoTokSettings activeRegionOverride];
    if (region && region.mnc.length > 0) {
        return region.mnc;
    }
    return %orig;
}

- (NSString *)carrierName {
    KyoTokRegionOption *region = [KyoTokSettings activeRegionOverride];
    if (region && region.carrierName.length > 0) {
        return region.carrierName;
    }
    return %orig;
}

%end

%hook TTKStoreRegionService

- (id)getStoreRegion {
    KyoTokRegionOption *region = [KyoTokSettings activeRegionOverride];
    if (region) return region.code;
    return %orig;
}

- (id)storeRegion {
    KyoTokRegionOption *region = [KyoTokSettings activeRegionOverride];
    if (region) return region.code;
    return %orig;
}

%end

%hook TTKStoreRegionModel

- (id)storeRegion {
    KyoTokRegionOption *region = [KyoTokSettings activeRegionOverride];
    if (region) return region.code;
    return %orig;
}

%end

%hook BDInstallGlobalConfig

- (id)currentAppRegion {
    KyoTokRegionOption *region = [KyoTokSettings activeRegionOverride];
    if (region) return region.code;
    return %orig;
}

%end

%hook TTInstallIDManager

- (id)currentAppRegion {
    KyoTokRegionOption *region = [KyoTokSettings activeRegionOverride];
    if (region) return region.code;
    return %orig;
}

%end

%hook TTNetworkManager

- (id)userRegion {
    KyoTokRegionOption *region = [KyoTokSettings activeRegionOverride];
    if (region) return region.code;
    return %orig;
}

%end

%hook TTLHAppBaseInfo

- (id)carrierRegion {
    KyoTokRegionOption *region = [KyoTokSettings activeRegionOverride];
    if (region) return region.code;
    return %orig;
}

%end

%hook AWESecurity

- (id)storeRegion {
    KyoTokRegionOption *region = [KyoTokSettings activeRegionOverride];
    if (region) return region.code;
    return %orig;
}

%end

%end

#pragma mark - System & Link Hooks (Safari Links, Anti-HDR Metal, 120Hz ProMotion, Quiet StoreKit)

%group SystemHooks

%hook AWERouter

+ (BOOL)transferToWebViewWithURLString:(NSString *)urlString {
    if (KyoTokTryOpenExternalInSafari(urlString)) {
        return YES;
    }
    return %orig(urlString);
}

+ (BOOL)transferToWebViewWithURLString:(NSString *)urlString paramsDictionary:(id)params {
    if (KyoTokTryOpenExternalInSafari(urlString)) {
        return YES;
    }
    return %orig(urlString, params);
}

+ (void)routeWithWebURL:(id)webURL adInfo:(id)adInfo queries:(id)queries {
    if (KyoTokTryOpenExternalInSafari(webURL)) {
        return;
    }
    %orig(webURL, adInfo, queries);
}

%end

%hook CAMetalLayer

- (void)setWantsExtendedDynamicRangeContent:(BOOL)wants {
    if ([KyoTokSettings boolForKey:@"anti_hdr"]) {
        %orig(NO);
        return;
    }
    %orig(wants);
}

%end

%hook CADisplayLink

- (void)setPreferredFramesPerSecond:(NSInteger)fps {
    if ([KyoTokSettings boolForKey:@"promotion_120"] && fps >= 30 && fps < 120) {
        %orig(120);
        return;
    }
    %orig(fps);
}

- (void)setPreferredFrameRateRange:(CAFrameRateRange)range {
    if ([KyoTokSettings boolForKey:@"promotion_120"] && range.maximum >= 30.0f && range.maximum < 120.0f) {
        CAFrameRateRange upgraded = CAFrameRateRangeMake(range.minimum, 120.0f, 120.0f);
        %orig(upgraded);
        return;
    }
    %orig(range);
}

%end

%hook SKStoreReviewController

+ (void)requestReview {
    if ([KyoTokSettings boolForKey:@"quiet_storekit"]) {
        return;
    }
    %orig;
}

+ (void)requestReviewInScene:(UIWindowScene *)windowScene {
    if ([KyoTokSettings boolForKey:@"quiet_storekit"]) {
        return;
    }
    %orig(windowScene);
}

%end

%end


#pragma mark - Swift Liquid Glass Master Gates

%group LiquidGlassSwiftHooks

static inline BOOL KyoTokGlassChromePanelsOn(void) {
    return [KyoTokSettings boolForKey:@"exp_glass_panels"] ||
           ([KyoTokSettings boolForKey:@"lg_tiktok_master"] && [KyoTokSettings boolForKey:@"lg_panels"]);
}

static inline BOOL KyoTokGlassFloatingPillsOn(void) {
    return [KyoTokSettings boolForKey:@"lg_tiktok_master"] &&
           [KyoTokSettings boolForKey:@"lg_floating_pills"];
}

%hook TUXAppInfoUtils

+ (BOOL)supportLiquidGlass {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"] ||
        [KyoTokSettings boolForKey:@"exp_glass_panels"] ||
        [KyoTokSettings boolForKey:@"lg_tiktok_master"]) {
        static BOOL logged = NO;
        if (!logged) {
            logged = YES;
            os_log(OS_LOG_DEFAULT, "KyoTok native TUXAppInfoUtils.supportLiquidGlass = YES (orig=%d)", %orig);
        }
        return YES;
    }
    return %orig;
}

%end

%hook TUXExperiments

- (BOOL)isTabBarUpdateEnabled {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"]) {
        static BOOL logged = NO;
        if (!logged) {
            logged = YES;
            os_log(OS_LOG_DEFAULT, "KyoTok native TUXExperiments.isTabBarUpdateEnabled = YES (orig=%d)", %orig);
        }
        return YES;
    }
    return %orig;
}

- (BOOL)isNavBarUpdateEnabled {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"] ||
        [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_feed_top"] ||
        [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_inbox_chrome"]) return YES;
    return %orig;
}

- (BOOL)isSearchBarUpdateEnabled {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"] ||
        [KyoTokSettings isLiquidSuiteEnabledForKey:@"lg_search_bar"]) return YES;
    return %orig;
}

- (BOOL)isSegmentedControlUpdateEnabled {
    if ([KyoTokSettings boolForKey:@"liquid_glass_tabbar"] ||
        KyoTokGlassChromePanelsOn()) return YES;
    return %orig;
}

- (BOOL)isLiquidGlassButtonEnabled {
    if (KyoTokGlassFloatingPillsOn()) return YES;
    return %orig;
}

- (BOOL)isLiquidGlassMenuEnabled {
    if (KyoTokGlassChromePanelsOn()) return YES;
    return %orig;
}

- (BOOL)isLiquidGlassToastEnabled {
    if (KyoTokGlassFloatingPillsOn()) return YES;
    return %orig;
}

- (BOOL)isLiquidGlassBottomToastEnabled {
    if (KyoTokGlassFloatingPillsOn()) return YES;
    return %orig;
}

- (BOOL)isLiquidGlassFloatingNoticeEnabled {
    if (KyoTokGlassFloatingPillsOn()) return YES;
    return %orig;
}

- (BOOL)isLiquidGlassPopoverEnabled {
    if (KyoTokGlassChromePanelsOn()) return YES;
    return %orig;
}

- (BOOL)isLiquidGlassSheetEnabled {
    if (KyoTokGlassChromePanelsOn()) return YES;
    return %orig;
}

- (BOOL)isLiquidGlassDialogEnabled {
    if (KyoTokGlassChromePanelsOn()) return YES;
    return %orig;
}

- (BOOL)isLiquidGlassModalEnabled {
    if (KyoTokGlassChromePanelsOn()) return YES;
    return %orig;
}

%end

%end

#pragma mark - Experimental UI & A/B Flag Hooks

%group ExperimentalHooks

%hook TTKFeedTabConfig

+ (BOOL)enableSlideHaptic {
    if ([KyoTokSettings boolForKey:@"exp_slide_haptic"]) return YES;
    return %orig;
}

%end

%hook TTKFeedTopTabUIConfig

+ (BOOL)enableThemeAnimationWhenScrollIndexDidChange {
    if ([KyoTokSettings boolForKey:@"exp_toptab_theme_anim"]) return YES;
    return %orig;
}

+ (BOOL)enableThemeChangeAnimationOpt {
    if ([KyoTokSettings boolForKey:@"exp_toptab_change_opt"]) return YES;
    return %orig;
}

%end

%hook TTKInboxConfig

+ (BOOL)enableBadgeSpeedOptimize {
    if ([KyoTokSettings boolForKey:@"exp_inbox_badge_opt"]) return YES;
    return %orig;
}

%end

%hook TTKAutoPickABConfig

+ (BOOL)newPanelEnableThemeRetrospect {
    if ([KyoTokSettings boolForKey:@"exp_panel_retrospect"]) return YES;
    return %orig;
}

%end

%hook TTKClientABTest

+ (NSInteger)nujRevampEnableDarkMode {
    if (UIScreen.mainScreen.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark) {
        return 1;
    }
    return %orig;
}

%end

%end

%group BDABOverrideHooks

%hook BDABTestManager

+ (id)getExperimentValueForKey:(id)key withExposure:(BOOL)exposure {
    if ([key isKindOfClass:[NSString class]]) {
        id overrideVal = KyoTokLiquidSuiteOverrideForABKey((NSString *)key);
        if (overrideVal != nil) {
            return overrideVal;
        }
    }
    return %orig(key, exposure);
}

%end

%end



void KyoTokInitSystemHooks(void) {
    %init(RegionHooks);
    %init(SystemHooks);
    %init(ExperimentalHooks);
    %init(LiquidGlassSwiftHooks,
          TUXAppInfoUtils = objc_getClass("_TtC12TUXSwiftBase15TUXAppInfoUtils"),
          TUXExperiments = objc_getClass("_TtC12TUXSwiftBase14TUXExperiments"));
    if (objc_getClass("BDABTestManager")) {
        %init(BDABOverrideHooks);
    }
}
