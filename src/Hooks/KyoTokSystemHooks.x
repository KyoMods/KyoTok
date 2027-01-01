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


#pragma mark - Region Spoof & Russian Region-Lock Bypass Helpers

static BOOL KyoTokIsRUCode(id val) {
    if (![val isKindOfClass:[NSString class]]) return NO;
    NSString *s = [(NSString *)val stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    return [s caseInsensitiveCompare:@"RU"] == NSOrderedSame ||
           [s caseInsensitiveCompare:@"RUS"] == NSOrderedSame;
}

static BOOL KyoTokIsRUMCC(id val) {
    if (![val isKindOfClass:[NSString class]]) return NO;
    return [(NSString *)val hasPrefix:@"250"];
}

static KyoTokRegionOption *KyoTokFallbackNonRURegion(void) {
    return [KyoTokSettings regionForCode:@"US"];
}

static KyoTokRegionOption *KyoTokEffectiveRegionForCode(id origCode) {
    KyoTokRegionOption *override = [KyoTokSettings activeRegionOverride];
    if (override) return override;
    if (KyoTokIsRUCode(origCode)) return KyoTokFallbackNonRURegion();
    return nil;
}

static KyoTokRegionOption *KyoTokEffectiveRegionForMCC(id origMCC) {
    KyoTokRegionOption *override = [KyoTokSettings activeRegionOverride];
    if (override) return override;
    if (KyoTokIsRUMCC(origMCC)) return KyoTokFallbackNonRURegion();
    return nil;
}

static NSString *KyoTokSpoofedMCCMNC(KyoTokRegionOption *region) {
    if (!region || !region.mcc.length) return @"310410";
    return [NSString stringWithFormat:@"%@%@", region.mcc, region.mnc ?: @""];
}

#pragma mark - Region Spoof Hooks (Carrier, Locale & TikTok Region Services)

%group RegionHooks

%hook NSLocale

- (NSString *)countryCode {
    NSString *orig = %orig;
    KyoTokRegionOption *region = KyoTokEffectiveRegionForCode(orig);
    if (region) return region.code;
    return orig;
}

- (NSString *)regionCode {
    NSString *orig = %orig;
    KyoTokRegionOption *region = KyoTokEffectiveRegionForCode(orig);
    if (region) return region.code;
    return orig;
}

- (id)objectForKey:(NSLocaleKey)key {
    id orig = %orig(key);
    if ([key isEqual:NSLocaleCountryCode]) {
        KyoTokRegionOption *region = KyoTokEffectiveRegionForCode(orig);
        if (region) return region.code;
    }
    return orig;
}

%end

static BOOL KyoTokDetectedRUSIM = NO;

%hook CTCarrier

- (NSString *)isoCountryCode {
    NSString *orig = %orig;
    if (KyoTokIsRUCode(orig)) KyoTokDetectedRUSIM = YES;
    KyoTokRegionOption *region = KyoTokEffectiveRegionForCode(orig);
    if (region) {
        return region.code.lowercaseString;
    }
    return orig;
}

- (NSString *)mobileCountryCode {
    NSString *orig = %orig;
    if (KyoTokIsRUMCC(orig)) KyoTokDetectedRUSIM = YES;
    KyoTokRegionOption *region = KyoTokEffectiveRegionForMCC(orig);
    if (region && region.mcc.length > 0) {
        return region.mcc;
    }
    return orig;
}

- (NSString *)mobileNetworkCode {
    NSString *orig = %orig;
    KyoTokRegionOption *region = [KyoTokSettings activeRegionOverride];
    if (!region && KyoTokDetectedRUSIM) {
        region = KyoTokFallbackNonRURegion();
    }
    if (region && region.mnc.length > 0) {
        return region.mnc;
    }
    return orig;
}

- (NSString *)carrierName {
    NSString *orig = %orig;
    KyoTokRegionOption *region = [KyoTokSettings activeRegionOverride];
    if (!region && (KyoTokDetectedRUSIM || ([orig isKindOfClass:[NSString class]] && ({
        NSString *low = orig.lowercaseString;
        [low containsString:@"mts"] || [low containsString:@"мтс"] ||
        [low containsString:@"megafon"] || [low containsString:@"мегафон"] ||
        [low containsString:@"beeline"] || [low containsString:@"билайн"] ||
        [low containsString:@"tele2"] || [low containsString:@"t2"] ||
        [low containsString:@"yota"] || [low containsString:@"tinkoff"] ||
        [low containsString:@"rostelecom"];
    })))) {
        region = KyoTokFallbackNonRURegion();
    }
    if (region && region.carrierName.length > 0) {
        return region.carrierName;
    }
    return orig;
}

%end

%hook TTKStoreRegionService

- (id)getStoreRegion {
    id orig = %orig;
    KyoTokRegionOption *region = KyoTokEffectiveRegionForCode(orig);
    if (region) return region.code;
    return orig;
}

- (id)storeRegion {
    id orig = %orig;
    KyoTokRegionOption *region = KyoTokEffectiveRegionForCode(orig);
    if (region) return region.code;
    return orig;
}

%end

%hook TTKStoreRegionModel

- (id)storeRegion {
    id orig = %orig;
    KyoTokRegionOption *region = KyoTokEffectiveRegionForCode(orig);
    if (region) return region.code;
    return orig;
}

%end

%hook BDInstallGlobalConfig

- (id)currentAppRegion {
    id orig = %orig;
    KyoTokRegionOption *region = KyoTokEffectiveRegionForCode(orig);
    if (region) return region.code;
    return orig;
}

%end

%hook TTInstallIDManager

- (id)currentAppRegion {
    id orig = %orig;
    KyoTokRegionOption *region = KyoTokEffectiveRegionForCode(orig);
    if (region) return region.code;
    return orig;
}

%end

%hook TTNetworkManager

- (id)userRegion {
    id orig = %orig;
    KyoTokRegionOption *region = KyoTokEffectiveRegionForCode(orig);
    if (region) return region.code;
    return orig;
}

%end

%hook TTLHAppBaseInfo

- (id)carrierRegion {
    id orig = %orig;
    KyoTokRegionOption *region = KyoTokEffectiveRegionForCode(orig);
    if (region) return region.code;
    return orig;
}

%end

%hook AWESecurity

- (id)storeRegion {
    id orig = %orig;
    KyoTokRegionOption *region = KyoTokEffectiveRegionForCode(orig);
    if (region) return region.code;
    return orig;
}

%end

%end

%group TikTokRegionManagerHooks

%hook TIKTOKRegionManager

+ (id)region {
    id orig = %orig;
    KyoTokRegionOption *r = KyoTokEffectiveRegionForCode(orig);
    return r ? r.code : orig;
}

+ (id)localRegion {
    id orig = %orig;
    KyoTokRegionOption *r = KyoTokEffectiveRegionForCode(orig);
    return r ? r.code : orig;
}

+ (id)systemRegion {
    id orig = %orig;
    KyoTokRegionOption *r = KyoTokEffectiveRegionForCode(orig);
    return r ? r.code : orig;
}

+ (id)carrierRegion {
    id orig = %orig;
    KyoTokRegionOption *r = KyoTokEffectiveRegionForCode(orig);
    return r ? r.code : orig;
}

+ (id)mccmnc {
    id orig = %orig;
    KyoTokRegionOption *r = KyoTokEffectiveRegionForMCC(orig);
    return r ? KyoTokSpoofedMCCMNC(r) : orig;
}

+ (BOOL)isRegion:(id)code {
    if (KyoTokIsRUCode(code)) return NO;
    KyoTokRegionOption *override = [KyoTokSettings activeRegionOverride];
    if (override && [code isKindOfClass:[NSString class]]) {
        return [(NSString *)code caseInsensitiveCompare:override.code] == NSOrderedSame;
    }
    return %orig(code);
}

+ (BOOL)isInRegions:(id)regions {
    KyoTokRegionOption *override = [KyoTokSettings activeRegionOverride];
    if (override && [regions isKindOfClass:[NSArray class]]) {
        for (id item in (NSArray *)regions) {
            if ([item isKindOfClass:[NSString class]] &&
                [(NSString *)item caseInsensitiveCompare:override.code] == NSOrderedSame) {
                return YES;
            }
        }
        return NO;
    }
    if ([regions isKindOfClass:[NSArray class]]) {
        NSMutableArray *filtered = nil;
        for (id item in (NSArray *)regions) {
            if (KyoTokIsRUCode(item)) {
                if (!filtered) {
                    filtered = [(NSArray *)regions mutableCopy];
                }
                [filtered removeObject:item];
            }
        }
        if (filtered) {
            return filtered.count > 0 ? %orig(filtered) : NO;
        }
    }
    return %orig(regions);
}

%end

%end

%group OverseasRegionUtilsHooks

%hook IESOverseasFeatureRegionUtils

+ (id)getRegion {
    id orig = %orig;
    KyoTokRegionOption *r = KyoTokEffectiveRegionForCode(orig);
    return r ? r.code : orig;
}

%end

%end

%group GBLRegionServiceHooks

%hook GBLRegionServiceImpl

- (id)currentRegion {
    id orig = %orig;
    KyoTokRegionOption *r = KyoTokEffectiveRegionForCode(orig);
    return r ? r.code : orig;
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

#pragma mark - Block Force Update Hooks (TikTok 48.3.0)

%hook AWENewVersionAlertManager

- (void)showAlertViewWithInfo:(AWENewVersionCheckInfo *)info confirmAction:(id)confirm cancelAction:(id)cancel {
    if ([KyoTokSettings boolForKey:@"block_force_update"] &&
        [info isKindOfClass:%c(AWENewVersionCheckInfo)]) {
        NSNumber *force = [info forceUpdate];
        if ([force isKindOfClass:NSNumber.class] && force.boolValue) return;
    }
    %orig(info, confirm, cancel);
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
    return YES;
}

+ (BOOL)enableThemeChangeAnimationOpt {
    return YES;
}

%end

%hook TTKInboxConfig

+ (BOOL)enableBadgeSpeedOptimize {
    return YES;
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
    if (objc_getClass("TIKTOKRegionManager")) {
        %init(TikTokRegionManagerHooks);
    }
    if (objc_getClass("IESOverseasFeatureRegionUtils")) {
        %init(OverseasRegionUtilsHooks);
    }
    if (objc_getClass("GBLRegionServiceImpl")) {
        %init(GBLRegionServiceHooks);
    }
    %init(SystemHooks);
    %init(ExperimentalHooks);
    %init(LiquidGlassSwiftHooks,
          TUXAppInfoUtils = objc_getClass("_TtC12TUXSwiftBase15TUXAppInfoUtils"),
          TUXExperiments = objc_getClass("_TtC12TUXSwiftBase14TUXExperiments"));
    if (objc_getClass("BDABTestManager")) {
        %init(BDABOverrideHooks);
    }
}
