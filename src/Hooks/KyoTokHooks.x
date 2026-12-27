%config(generator=internal);
#import "KyoTokHooksPrivate.h"

void KyoTokInitFeatureHooks(void) {
    KyoTokInitFeedHooks();
    KyoTokInitTabBarHooks();
    KyoTokInitPlayerHooks();
    KyoTokInitSocialHooks();
    KyoTokInitCameraHooks();
    KyoTokInitVisualHooks();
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
    }];
    [nc addObserverForName:UISceneDidActivateNotification
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *note) {
        KyoTokHandleAppWillEnterForeground();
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
    }];
    [nc addObserverForName:UIApplicationDidBecomeActiveNotification
                    object:nil
                     queue:nil
                usingBlock:^(NSNotification *note) {
        KyoTokHandleAppWillEnterForeground();
    }];
    os_log(OS_LOG_DEFAULT, "KyoTok hooks initialized");
}
