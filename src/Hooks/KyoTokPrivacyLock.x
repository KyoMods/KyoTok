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
@property (nonatomic) BOOL visible;
@property (nonatomic) BOOL appeared;
@property (nonatomic) BOOL departing;
@property (nonatomic) BOOL leavingAfterFailure;
@end

@implementation KyoTokPrivacyScreen
@end

static const char KyoTokPrivacyScreenKey;
static const char KyoTokLastPublicTabKey;
static NSHashTable<KyoTokPrivacyScreen *> *KyoTokPrivacyScreens;
static __weak KyoTokPrivacyScreen *KyoTokAuthenticatingScreen;
static LAContext *KyoTokPrivacyContext;
static BOOL KyoTokPrivateSessionAuthorized;
static BOOL KyoTokPrivacyCoverForSnapshot;
static BOOL KyoTokPrivacyBackingOut;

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

static void KyoTokCancelPrivacyAuthentication(void) {
    LAContext *context = KyoTokPrivacyContext;
    KyoTokPrivacyContext = nil;
    KyoTokAuthenticatingScreen = nil;
    [context invalidate];
}

static BOOL KyoTokSelectPublicTab(UITabBarController *tabs) {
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

static BOOL KyoTokLeaveLockedScreen(UIViewController *controller) {
    for (UIViewController *parent = controller; parent; parent = parent.parentViewController) {
        if ([parent isKindOfClass:%c(AWEIMChatPanelContainerViewController)]) {
            [(AWEIMChatPanelContainerViewController *)parent dismissAnimated:NO completion:nil];
            return YES;
        }
        UINavigationController *nav = parent.navigationController;
        if (KyoTokIsChat(controller) && nav.topViewController == parent && nav.viewControllers.count > 1) {
            [nav popViewControllerAnimated:NO];
            return YES;
        }
        if (parent.presentingViewController && parent.presentingViewController.presentedViewController == parent) {
            [parent dismissViewControllerAnimated:NO completion:nil];
            return YES;
        }
    }

    return KyoTokSelectPublicTab(controller.tabBarController);
}

static void KyoTokUpdatePrivacyCover(KyoTokPrivacyScreen *state) {
    UIView *host = state.controller.viewIfLoaded;
    BOOL locked = state.visible && KyoTokPrivacyLockEnabled() &&
        (!KyoTokPrivateSessionAuthorized || KyoTokPrivacyCoverForSnapshot);
    if (!locked || !host) {
        [state.cover removeFromSuperview];
        return;
    }
    if (!state.cover) {
        UIBlurEffect *blur = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterial];
        UIView *cover = [[UIVisualEffectView alloc] initWithEffect:blur];
        if (UIAccessibilityIsReduceTransparencyEnabled()) {
            cover.backgroundColor = UIColor.systemBackgroundColor;
        }
        cover.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        cover.accessibilityViewIsModal = YES;
        cover.layer.zPosition = 1000;
        state.cover = cover;
    }
    if (state.cover.superview != host) {
        [host endEditing:YES];
        state.cover.frame = host.bounds;
        [host addSubview:state.cover];
    }
}

static void KyoTokUpdatePrivacyCovers(void) {
    for (KyoTokPrivacyScreen *state in KyoTokPrivacyScreens.allObjects) KyoTokUpdatePrivacyCover(state);
}

static KyoTokPrivacyScreen *KyoTokVisiblePrivacyScreen(void) {
    KyoTokPrivacyScreen *inbox = nil;
    for (KyoTokPrivacyScreen *state in KyoTokPrivacyScreens.allObjects) {
        UIView *view = state.controller.viewIfLoaded;
        if (!state.visible || state.departing || !view.window) continue;
        // A chat can appear inside a panel over an Inbox widget that stays visible.
        if (KyoTokIsChat(state.controller)) return state;
        UITabBarController *tabs = state.controller.tabBarController;
        if (!tabs.selectedViewController || KyoTokContainsPrivateTab(tabs.selectedViewController)) inbox = state;
    }
    return inbox;
}

static void KyoTokRejectPrivacyAuthentication(KyoTokPrivacyScreen *state) {
    state.leavingAfterFailure = YES;
    UITabBarController *tabs = state.controller.tabBarController;
    KyoTokPrivacyBackingOut = YES;
    if (state.panelContainer) {
        [state.panelContainer dismissAnimated:NO completion:nil];
    } else {
        KyoTokLeaveLockedScreen(state.controller);
    }
    // A canceled chat on a locked Inbox tab must not immediately prompt again.
    if (KyoTokContainsPrivateTab(tabs.selectedViewController)) KyoTokSelectPublicTab(tabs);
    KyoTokPrivacyBackingOut = NO;
}

static void KyoTokRequestPrivacyAuthentication(void) {
    if (KyoTokPrivacyBackingOut || KyoTokPrivacyContext || KyoTokPrivateSessionAuthorized ||
        !KyoTokPrivacyLockEnabled() ||
        UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    KyoTokPrivacyScreen *state = KyoTokVisiblePrivacyScreen();
    if (!state.appeared || state.leavingAfterFailure) return;
    for (UIViewController *parent = state.controller; parent; parent = parent.parentViewController) {
        if (parent.presentedViewController && !parent.presentedViewController.isBeingDismissed) return;
    }

    LAContext *context = [LAContext new];
    LAPolicy policy;
    BOOL noDeviceCredential;
    if (!KyoTokAuthenticationPolicy(context, &policy, &noDeviceCredential)) {
        if (noDeviceCredential) {
            KyoTokPrivateSessionAuthorized = YES;
            KyoTokUpdatePrivacyCovers();
        } else {
            KyoTokRejectPrivacyAuthentication(state);
        }
        return;
    }

    KyoTokPrivacyContext = context;
    KyoTokAuthenticatingScreen = state;
    __weak LAContext *weakContext = context;
    [context evaluatePolicy:policy localizedReason:KyoTokTr(@"Открыть «Входящие» и переписку") reply:^(BOOL success, __unused NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            LAContext *evaluated = weakContext;
            if (!evaluated || KyoTokPrivacyContext != evaluated) return;
            KyoTokPrivacyScreen *current = KyoTokAuthenticatingScreen;
            KyoTokPrivacyContext = nil;
            KyoTokAuthenticatingScreen = nil;

            KyoTokPrivacyScreen *front = KyoTokVisiblePrivacyScreen();
            if (!front || !KyoTokPrivacyLockEnabled()) return;
            if (success) {
                KyoTokPrivateSessionAuthorized = YES;
                KyoTokPrivacyCoverForSnapshot = NO;
                KyoTokUpdatePrivacyCovers();
            } else if (current.visible) {
                KyoTokRejectPrivacyAuthentication(front);
            }
        });
    }];
}

static void KyoTokPrivacyWillAppear(UIViewController *controller) {
    KyoTokPrivacyScreen *state = KyoTokPrivacyState(controller);
    if (!state.visible) state.leavingAfterFailure = NO;
    state.visible = YES;
    state.departing = NO;
    KyoTokUpdatePrivacyCover(state);
}

static void KyoTokPrivacyDidAppear(UIViewController *controller) {
    KyoTokPrivacyWillAppear(controller);
    KyoTokPrivacyScreen *state = objc_getAssociatedObject(controller, &KyoTokPrivacyScreenKey);
    state.appeared = YES;
    KyoTokRequestPrivacyAuthentication();
}

static void KyoTokPrivacyWillDisappear(UIViewController *controller) {
    KyoTokPrivacyScreen *state = objc_getAssociatedObject(controller, &KyoTokPrivacyScreenKey);
    state.appeared = NO;
    state.departing = YES;
    if (state && KyoTokAuthenticatingScreen == state) KyoTokCancelPrivacyAuthentication();
}

static void KyoTokRelockPrivateSession(void) {
    KyoTokCancelPrivacyAuthentication();
    KyoTokPrivateSessionAuthorized = NO;
    KyoTokUpdatePrivacyCovers();
}

static void KyoTokPrivacyDidDisappear(UIViewController *controller) {
    KyoTokPrivacyScreen *state = objc_getAssociatedObject(controller, &KyoTokPrivacyScreenKey);
    KyoTokPrivacyWillDisappear(controller);
    state.visible = NO;
    KyoTokUpdatePrivacyCover(state);

    if (!KyoTokVisiblePrivacyScreen()) KyoTokRelockPrivateSession();
    dispatch_async(dispatch_get_main_queue(), ^{
        KyoTokRequestPrivacyAuthentication();
    });
}

%group PrivacyLockHooks

%hook TTKTabBarController

- (void)setSelectedIndex:(NSInteger)index {
    UITabBarController *tabs = (UITabBarController *)self;
    KyoTokRememberPublicTab(tabs);
    %orig(index);
    KyoTokRememberPublicTab(tabs);
    if (!KyoTokContainsPrivateTab(tabs.selectedViewController) && !KyoTokVisiblePrivacyScreen()) {
        KyoTokRelockPrivateSession();
    }
}

- (void)updateTabStatusWithSelectedTab:(id)tab allowsRepeatSelect:(BOOL)repeat {
    KyoTokRememberPublicTab((UITabBarController *)self);
    %orig(tab, repeat);
    KyoTokRememberPublicTab((UITabBarController *)self);
}

%end

%hook TTKInboxWidgetViewController

- (void)viewWillAppear:(BOOL)animated {
    KyoTokPrivacyWillAppear(self);
    %orig(animated);
    KyoTokUpdatePrivacyCover(objc_getAssociatedObject(self, &KyoTokPrivacyScreenKey));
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

%hook AWEIMMessageBaseViewController

- (void)viewWillAppear:(BOOL)animated {
    KyoTokPrivacyWillAppear(self);
    %orig(animated);
    KyoTokUpdatePrivacyCover(objc_getAssociatedObject(self, &KyoTokPrivacyScreenKey));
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
    for (NSNotificationName name in @[ UIApplicationWillResignActiveNotification, UISceneWillDeactivateNotification ]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            if (KyoTokPrivateSessionAuthorized && !KyoTokPrivacyContext) {
                KyoTokPrivacyCoverForSnapshot = YES;
                KyoTokUpdatePrivacyCovers();
            }
        }];
    }
    for (NSNotificationName name in @[ UIApplicationDidEnterBackgroundNotification, UISceneDidEnterBackgroundNotification ]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            KyoTokPrivacyCoverForSnapshot = YES;
            KyoTokRelockPrivateSession();
        }];
    }
    for (NSNotificationName name in @[ UIApplicationDidBecomeActiveNotification, UISceneDidActivateNotification ]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            KyoTokPrivacyCoverForSnapshot = NO;
            KyoTokUpdatePrivacyCovers();
            KyoTokRequestPrivacyAuthentication();
        }];
    }
    [center addObserverForName:KyoTokSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
                   usingBlock:^(NSNotification *note) {
        NSString *changed = note.userInfo[KyoTokChangedSettingKey];
        if (![@[ @"lock_settings_faceid", @"__restore__", @"__reset__" ] containsObject:changed ?: @""]) return;
        if (!KyoTokPrivacyLockEnabled()) {
            KyoTokCancelPrivacyAuthentication();
            KyoTokPrivateSessionAuthorized = NO;
        }
        KyoTokUpdatePrivacyCovers();
        KyoTokRequestPrivacyAuthentication();
    }];
}
