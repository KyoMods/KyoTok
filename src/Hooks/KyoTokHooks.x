%config(generator=internal);
#import "KyoTokHooksPrivate.h"
#import "KyoTokScreenTime.h"
#import "KyoTokPrivacyLock.h"

void KyoTokInitFeatureHooks(void) {
    KyoTokStartScreenTimeTracking();
    KyoTokInitFeedHooks();
    KyoTokInitTabBarHooks();
    KyoTokInitPrivacyLock();
    KyoTokInitPlayerHooks();
    KyoTokInitSocialHooks();
    KyoTokInitAntiRevokeHooks();
    KyoTokInitLinkCleanerHooks();
    KyoTokInitCommentHooks();
    KyoTokInitCameraHooks();
    KyoTokInitVisualHooks();
    KyoTokInitNickGradientHooks();
    KyoTokInitStreakVisualHooks();
    KyoTokInitSystemHooks();
    KyoTokInitLiquidSuite();

    [NSNotificationCenter.defaultCenter addObserverForName:KyoTokSettingsDidChangeNotification
                                                    object:nil
                                                     queue:[NSOperationQueue mainQueue]
                                                usingBlock:^(NSNotification *note) {
        NSString *changed = note.userInfo[KyoTokChangedSettingKey];
        KyoTokHandleSettingChanged(changed);
    }];
    NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
    [nc addObserverForName:UISceneWillDeactivateNotification
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *note) {
        KyoTokHandleAppWillResignActive();
    }];
    [nc addObserverForName:UISceneDidEnterBackgroundNotification
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *note) {
        KyoTokHandleAppDidEnterBackground();
    }];
    [nc addObserverForName:UISceneWillEnterForegroundNotification
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *note) {
        KyoTokHandleAppWillEnterForeground();
        KyoTokScheduleAutoStreakCheck();
    }];
    [nc addObserverForName:UISceneDidActivateNotification
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *note) {
        KyoTokHandleAppWillEnterForeground();
        KyoTokScheduleAutoStreakCheck();
    }];
    [nc addObserverForName:UIApplicationWillResignActiveNotification
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *note) {
        KyoTokHandleAppWillResignActive();
    }];
    [nc addObserverForName:UIApplicationDidEnterBackgroundNotification
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *note) {
        KyoTokHandleAppDidEnterBackground();
    }];
    [nc addObserverForName:UIApplicationWillEnterForegroundNotification
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *note) {
        KyoTokHandleAppWillEnterForeground();
        KyoTokScheduleAutoStreakCheck();
    }];
    [nc addObserverForName:UIApplicationDidBecomeActiveNotification
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *note) {
        KyoTokHandleAppWillEnterForeground();
        KyoTokScheduleAutoStreakCheck();
    }];
    KyoTokScheduleAutoStreakCheck();
    os_log(OS_LOG_DEFAULT, "KyoTok hooks initialized");
}
