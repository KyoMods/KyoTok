%config(generator=internal);
#import "KyoTokHooksPrivate.h"
#import "KyoTokPrivacyLock.h"

@interface TTKInboxWidgetViewController : UIViewController
@end

@interface AWEIMMessageBaseViewController : UIViewController
@end

@interface AWEIMChatPanelContainerViewController : UIViewController
- (UIViewController *)contentVC;
- (void)dismissAnimated:(BOOL)animated completion:(dispatch_block_t)completion;
@end

@interface TTKInboxNavigationController : UINavigationController
@end

@interface KyoTokPrivacyScreen : NSObject
@property (nonatomic, weak) UIViewController *controller;
@property (nonatomic, weak) AWEIMChatPanelContainerViewController *panelContainer;
@property (nonatomic, strong) UIView *cover;
@property (nonatomic, strong) UIButton *unlock;
@property (nonatomic, strong) LAContext *context;
@property (nonatomic) BOOL visible;
@property (nonatomic) BOOL authorized;
@property (nonatomic) BOOL awaitingRetry;
@end

@implementation KyoTokPrivacyScreen
@end

static const char KyoTokPrivacyScreenKey;
static const char KyoTokLastPublicTabKey;
static NSHashTable<KyoTokPrivacyScreen *> *KyoTokPrivacyScreens;
static __weak KyoTokPrivacyScreen *KyoTokAuthenticatingScreen;

BOOL KyoTokAuthenticationPolicy(LAContext *context, LAPolicy *policy, BOOL *noDeviceCredential) {
    *noDeviceCredential = NO;
    NSError *ownerError = nil;
    *policy = LAPolicyDeviceOwnerAuthentication;
    if ([context canEvaluatePolicy:*policy error:&ownerError]) return YES;

    NSError *biometricError = nil;
    *policy = LAPolicyDeviceOwnerAuthenticationWithBiometrics;
    if ([context canEvaluatePolicy:*policy error:&biometricError]) return YES;
    if ([ownerError.domain isEqualToString:LAErrorDomain] && ownerError.code == LAErrorPasscodeNotSet &&
        [biometricError.domain isEqualToString:LAErrorDomain]) {
        *noDeviceCredential = biometricError.code == LAErrorBiometryNotAvailable ||
            biometricError.code == LAErrorBiometryNotEnrolled || biometricError.code == LAErrorPasscodeNotSet;
    }
    return NO;
}

static BOOL KyoTokPrivacyLockEnabled(void) {
    return [KyoTokSettings boolForKey:@"lock_settings_faceid"];
}

static BOOL KyoTokIsChat(UIViewController *controller) {
    return [controller isKindOfClass:%c(AWEIMMessageBaseViewController)];
}

static BOOL KyoTokIsInbox(UIViewController *controller) {
    return [controller isKindOfClass:%c(TTKInboxWidgetViewController)] ||
        [controller isKindOfClass:%c(TTKInboxNavigationController)] ||
        [controller isKindOfClass:objc_getClass("TTKInboxSplitViewController")];
}

static BOOL KyoTokContainsPrivateTab(UIViewController *controller) {
    if (KyoTokIsInbox(controller) || KyoTokIsChat(controller)) return YES;
    for (UIViewController *child in controller.childViewControllers) {
        if (KyoTokContainsPrivateTab(child)) return YES;
    }
    return NO;
}

static void KyoTokRememberPublicTab(UITabBarController *tabs) {
    if (tabs.selectedViewController && !KyoTokContainsPrivateTab(tabs.selectedViewController)) {
        objc_setAssociatedObject(tabs, &KyoTokLastPublicTabKey, @(tabs.selectedIndex), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

static KyoTokPrivacyScreen *KyoTokPrivacyState(UIViewController *controller) {
    KyoTokPrivacyScreen *state = objc_getAssociatedObject(controller, &KyoTokPrivacyScreenKey);
    if (!state && controller) {
        state = [KyoTokPrivacyScreen new];
        state.controller = controller;
        objc_setAssociatedObject(controller, &KyoTokPrivacyScreenKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [KyoTokPrivacyScreens addObject:state];
    }
    return state;
}

static void KyoTokCancelPrivacyAuthentication(KyoTokPrivacyScreen *state) {
    if (KyoTokAuthenticatingScreen == state) KyoTokAuthenticatingScreen = nil;
    [state.context invalidate];
    state.context = nil;
}

static BOOL KyoTokLeaveLockedScreen(UIViewController *controller) {
    for (UIViewController *parent = controller; parent; parent = parent.parentViewController) {
        if ([parent isKindOfClass:%c(AWEIMChatPanelContainerViewController)]) {
            [(AWEIMChatPanelContainerViewController *)parent dismissAnimated:YES completion:nil];
            return YES;
        }
        UINavigationController *nav = parent.navigationController;
        if (KyoTokIsChat(controller) && nav.topViewController == parent && nav.viewControllers.count > 1) {
            [nav popViewControllerAnimated:YES];
            return YES;
        }
        if (parent.presentingViewController && parent.presentingViewController.presentedViewController == parent) {
            [parent dismissViewControllerAnimated:YES completion:nil];
            return YES;
        }
    }

    UITabBarController *tabs = controller.tabBarController;
    if (![tabs isKindOfClass:%c(TTKTabBarController)]) return NO;
    NSArray<UIViewController *> *destinations = tabs.viewControllers;
    NSNumber *previous = objc_getAssociatedObject(tabs, &KyoTokLastPublicTabKey);
    NSUInteger index = previous ? previous.unsignedIntegerValue : NSNotFound;
    if (index >= destinations.count || index == tabs.selectedIndex || KyoTokContainsPrivateTab(destinations[index])) {
        index = [destinations indexOfObjectPassingTest:^BOOL(UIViewController *destination, NSUInteger candidate, __unused BOOL *stop) {
            return candidate != tabs.selectedIndex && !KyoTokContainsPrivateTab(destination);
        }];
    }
    if (index >= destinations.count) return NO;
    tabs.selectedIndex = index;
    return YES;
}

static void KyoTokRequestPrivacyAuthentication(KyoTokPrivacyScreen *state);

static void KyoTokUpdatePrivacyCover(KyoTokPrivacyScreen *state) {
    UIView *host = state.controller.viewIfLoaded;
    BOOL locked = KyoTokPrivacyLockEnabled() &&
        (!state.authorized || UIApplication.sharedApplication.applicationState != UIApplicationStateActive);
    if (!locked || !host) {
        [state.cover removeFromSuperview];
        return;
    }
    if (!state.cover) {
        UIView *cover = [[UIView alloc] initWithFrame:host.bounds];
        cover.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        cover.backgroundColor = UIColor.systemBackgroundColor;
        cover.accessibilityViewIsModal = YES;
        cover.layer.zPosition = 1000;

        UIButton *unlock = [UIButton buttonWithType:UIButtonTypeSystem];
        unlock.translatesAutoresizingMaskIntoConstraints = NO;
        unlock.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
        unlock.titleLabel.adjustsFontForContentSizeCategory = YES;
        __weak KyoTokPrivacyScreen *weakState = state;
        [unlock addAction:[UIAction actionWithHandler:^(__unused UIAction *action) {
            KyoTokPrivacyScreen *current = weakState;
            current.awaitingRetry = NO;
            KyoTokRequestPrivacyAuthentication(current);
        }] forControlEvents:UIControlEventTouchUpInside];
        [cover addSubview:unlock];
        [NSLayoutConstraint activateConstraints:@[
            [unlock.centerXAnchor constraintEqualToAnchor:cover.centerXAnchor],
            [unlock.centerYAnchor constraintEqualToAnchor:cover.centerYAnchor],
        ]];
        state.cover = cover;
        state.unlock = unlock;
    }
    if (state.cover.superview != host) {
        [host endEditing:YES];
        state.cover.frame = host.bounds;
        [host addSubview:state.cover];
    }
    [state.unlock setTitle:KyoTokTr(@"Разблокировать сообщения") forState:UIControlStateNormal];
    state.unlock.enabled = !state.context;
}

static void KyoTokRejectPrivacyAuthentication(KyoTokPrivacyScreen *state) {
    state.awaitingRetry = YES;
    KyoTokUpdatePrivacyCover(state);
    if (state.panelContainer) {
        [state.panelContainer dismissAnimated:YES completion:nil];
    } else {
        KyoTokLeaveLockedScreen(state.controller);
    }
}

static void KyoTokRequestPrivacyAuthentication(KyoTokPrivacyScreen *state) {
    if (!state.visible || state.awaitingRetry || !state.controller.viewIfLoaded.window ||
        !KyoTokPrivacyLockEnabled() || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    if (state.authorized) {
        KyoTokUpdatePrivacyCover(state);
        return;
    }
    if (KyoTokAuthenticatingScreen) return;
    for (UIViewController *parent = state.controller; parent; parent = parent.parentViewController) {
        if (parent.presentedViewController && !parent.presentedViewController.isBeingDismissed) return;
    }

    LAContext *context = [LAContext new];
    LAPolicy policy;
    BOOL noDeviceCredential;
    if (!KyoTokAuthenticationPolicy(context, &policy, &noDeviceCredential)) {
        if (noDeviceCredential) {
            state.authorized = YES;
            KyoTokUpdatePrivacyCover(state);
        } else {
            KyoTokRejectPrivacyAuthentication(state);
        }
        return;
    }

    KyoTokAuthenticatingScreen = state;
    state.context = context;
    KyoTokUpdatePrivacyCover(state);
    __weak KyoTokPrivacyScreen *weakState = state;
    __weak LAContext *weakContext = context;
    [context evaluatePolicy:policy localizedReason:KyoTokTr(@"Открыть Входящие и переписку") reply:^(BOOL success, __unused NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            KyoTokPrivacyScreen *current = weakState;
            LAContext *evaluated = weakContext;
            if (!evaluated || current.context != evaluated) return;
            KyoTokCancelPrivacyAuthentication(current);
            if (!current.visible || !KyoTokPrivacyLockEnabled()) return;
            if (success) {
                current.authorized = YES;
                KyoTokUpdatePrivacyCover(current);
            } else {
                KyoTokRejectPrivacyAuthentication(current);
            }
        });
    }];
}

static void KyoTokPrivacyWillAppear(UIViewController *controller) {
    KyoTokPrivacyScreen *state = KyoTokPrivacyState(controller);
    if (!state.visible) state.awaitingRetry = NO;
    if (KyoTokPrivacyLockEnabled()) [controller loadViewIfNeeded];
    KyoTokUpdatePrivacyCover(state);
}

static void KyoTokPrivacyDidAppear(UIViewController *controller) {
    KyoTokPrivacyScreen *state = KyoTokPrivacyState(controller);
    state.visible = YES;
    KyoTokUpdatePrivacyCover(state);
    KyoTokRequestPrivacyAuthentication(state);
}

static void KyoTokPrivacyWillDisappear(UIViewController *controller) {
    KyoTokPrivacyScreen *state = KyoTokPrivacyState(controller);
    state.visible = NO;
    state.authorized = NO;
    KyoTokCancelPrivacyAuthentication(state);
}

static void KyoTokPrivacyDidDisappear(UIViewController *controller) {
    KyoTokPrivacyScreen *state = KyoTokPrivacyState(controller);
    KyoTokPrivacyWillDisappear(controller);
    KyoTokUpdatePrivacyCover(state);

    // A previous private screen can become visible before the dismissed one finishes disappearing.
    dispatch_async(dispatch_get_main_queue(), ^{
        for (KyoTokPrivacyScreen *visible in KyoTokPrivacyScreens.allObjects) {
            if (visible.visible) KyoTokRequestPrivacyAuthentication(visible);
        }
    });
}

%group PrivacyLockHooks

%hook TTKTabBarController

- (void)setSelectedIndex:(NSInteger)index {
    KyoTokRememberPublicTab((UITabBarController *)self);
    %orig(index);
    KyoTokRememberPublicTab((UITabBarController *)self);
}

- (void)updateTabStatusWithSelectedTab:(id)tab allowsRepeatSelect:(BOOL)repeat {
    %orig(tab, repeat);
    KyoTokRememberPublicTab((UITabBarController *)self);
}

%end

%hook TTKInboxWidgetViewController

- (void)viewWillAppear:(BOOL)animated {
    KyoTokPrivacyWillAppear(self);
    %orig(animated);
    KyoTokUpdatePrivacyCover(KyoTokPrivacyState(self));
}

- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    KyoTokPrivacyDidAppear(self);
}

- (void)viewWillDisappear:(BOOL)animated {
    KyoTokPrivacyWillDisappear(self);
    %orig(animated);
}

- (void)viewDidDisappear:(BOOL)animated {
    %orig(animated);
    KyoTokPrivacyDidDisappear(self);
}

%end

%hook TTKInboxNavigationController

- (void)pushViewController:(UIViewController *)controller animated:(BOOL)animated {
    if (KyoTokIsChat(controller)) KyoTokPrivacyWillAppear(controller);
    %orig(controller, animated);
}

%end

%hook AWEIMMessageBaseViewController

- (void)viewWillAppear:(BOOL)animated {
    KyoTokPrivacyWillAppear(self);
    %orig(animated);
    KyoTokUpdatePrivacyCover(KyoTokPrivacyState(self));
}

- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    KyoTokPrivacyDidAppear(self);
}

- (void)viewWillDisappear:(BOOL)animated {
    KyoTokPrivacyWillDisappear(self);
    %orig(animated);
}

- (void)viewDidDisappear:(BOOL)animated {
    %orig(animated);
    KyoTokPrivacyDidDisappear(self);
}

%end

%hook AWEIMChatPanelContainerViewController

- (void)viewWillAppear:(BOOL)animated {
    UIViewController *content = [self contentVC];
    if (KyoTokIsChat(content)) {
        KyoTokPrivacyState(content).panelContainer = self;
        KyoTokPrivacyWillAppear(content);
    }
    %orig(animated);
}

- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    UIViewController *content = [self contentVC];
    if (KyoTokIsChat(content)) KyoTokPrivacyDidAppear(content);
}

- (void)viewDidDisappear:(BOOL)animated {
    %orig(animated);
    UIViewController *content = [self contentVC];
    if (KyoTokIsChat(content)) {
        KyoTokPrivacyState(content).panelContainer = nil;
        KyoTokPrivacyDidDisappear(content);
    }
}

%end

%end

void KyoTokInitPrivacyLock(void) {
    KyoTokPrivacyScreens = [NSHashTable weakObjectsHashTable];
    %init(PrivacyLockHooks);
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSString *name in @[ UIApplicationWillResignActiveNotification, UISceneWillDeactivateNotification ]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            for (KyoTokPrivacyScreen *state in KyoTokPrivacyScreens.allObjects) {
                state.authorized = NO;
                if (state.visible) KyoTokUpdatePrivacyCover(state);
            }
        }];
    }
    for (NSString *name in @[ UIApplicationDidEnterBackgroundNotification, UISceneDidEnterBackgroundNotification ]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            for (KyoTokPrivacyScreen *state in KyoTokPrivacyScreens.allObjects) {
                KyoTokCancelPrivacyAuthentication(state);
                state.authorized = NO;
                state.awaitingRetry = NO;
                if (state.visible) KyoTokUpdatePrivacyCover(state);
            }
        }];
    }
    for (NSString *name in @[ UIApplicationDidBecomeActiveNotification, UISceneDidActivateNotification ]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            for (KyoTokPrivacyScreen *state in KyoTokPrivacyScreens.allObjects) {
                if (state.visible) KyoTokRequestPrivacyAuthentication(state);
            }
        }];
    }
    [center addObserverForName:KyoTokSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
        NSString *changed = note.userInfo[KyoTokChangedSettingKey];
        if (![@[ @"lock_settings_faceid", @"__restore__", @"__reset__" ] containsObject:changed ?: @""]) return;
        for (KyoTokPrivacyScreen *state in KyoTokPrivacyScreens.allObjects) {
            if (!KyoTokPrivacyLockEnabled()) {
                KyoTokCancelPrivacyAuthentication(state);
                state.authorized = NO;
            }
            if (state.visible) KyoTokUpdatePrivacyCover(state);
        }
    }];
}
