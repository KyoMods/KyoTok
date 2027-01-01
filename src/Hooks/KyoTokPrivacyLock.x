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

@interface TTKClassifiedNoticeTabController : UIViewController
@end

@interface KyoTokClassifiedActivityController : UIViewController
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
static __weak UIViewController *KyoTokAuthenticatingScope;
static __weak UIViewController *KyoTokAuthorizedScope;
static __weak UITabBarController *KyoTokAuthorizedTabs;
static __weak UITabBarController *KyoTokAuthenticatingTabs;
static LAContext *KyoTokPrivacyContext;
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

static BOOL KyoTokContainsInbox(UIViewController *controller) {
    if (KyoTokIsInbox(controller)) return YES;
    NSArray<UIViewController *> *children = controller.childViewControllers;
    if ([controller isKindOfClass:UINavigationController.class]) {
        children = ((UINavigationController *)controller).viewControllers;
    }
    for (UIViewController *child in children) {
        if (KyoTokContainsInbox(child)) return YES;
    }
    return NO;
}

static BOOL KyoTokContainsPrivateTab(UIViewController *controller) {
    return KyoTokContainsInbox(controller) || KyoTokIsChat(controller);
}

static UITabBarController *KyoTokPrivacyTabs(KyoTokPrivacyScreen *state) {
    UIViewController *controller = state.panelContainer ?: state.controller;
    for (UIViewController *presented = controller; presented;
         presented = presented.parentViewController ?: presented.presentingViewController) {
        if ([presented isKindOfClass:%c(TTKTabBarController)]) return (UITabBarController *)presented;
        if (presented.tabBarController) return presented.tabBarController;
    }
    return nil;
}

static UIViewController *KyoTokPrivacyScope(KyoTokPrivacyScreen *state) {
    UITabBarController *tabs = KyoTokPrivacyTabs(state);
    UIViewController *selected = tabs.selectedViewController;
    if (KyoTokContainsInbox(selected)) return selected;

    UIViewController *controller = state.controller;
    UIViewController *inbox = nil;
    for (UIViewController *parent = controller; parent; parent = parent.parentViewController) {
        if (KyoTokIsInbox(parent)) inbox = parent;
    }
    if (!selected) {
        UINavigationController *nav = controller.navigationController;
        if (KyoTokContainsInbox(nav)) return nav;
        if (inbox) return inbox;
    }
    return controller;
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
    KyoTokAuthenticatingScope = nil;
    KyoTokAuthenticatingTabs = nil;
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
            [(AWEIMChatPanelContainerViewController *)parent dismissAnimated:YES completion:nil];
            return YES;
        }
        UINavigationController *nav = parent.navigationController;
        if (!KyoTokIsInbox(controller) && nav.topViewController == parent && nav.viewControllers.count > 1) {
            [nav popViewControllerAnimated:YES];
            return YES;
        }
        if (parent.presentingViewController && parent.presentingViewController.presentedViewController == parent) {
            [parent dismissViewControllerAnimated:YES completion:nil];
            return YES;
        }
    }

    return KyoTokSelectPublicTab(controller.tabBarController);
}

static void KyoTokUpdatePrivacyCover(KyoTokPrivacyScreen *state) {
    UIView *host = state.controller.viewIfLoaded;
    BOOL locked = state.visible && KyoTokPrivacyLockEnabled() &&
        (KyoTokAuthorizedScope != KyoTokPrivacyScope(state) || KyoTokPrivacyCoverForSnapshot);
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
    KyoTokPrivacyScreen *front = nil;
    for (KyoTokPrivacyScreen *state in KyoTokPrivacyScreens.allObjects) {
        UIView *view = state.controller.viewIfLoaded;
        if (!state.visible || state.departing || !view.window || view.hidden || !state.appeared) continue;
        UITabBarController *tabs = KyoTokPrivacyTabs(state);
        if (KyoTokIsInbox(state.controller) && tabs.selectedViewController && !KyoTokContainsInbox(tabs.selectedViewController)) continue;
        // Prefer content to its navigation container, and an open chat to the Inbox behind it.
        if (KyoTokIsChat(state.controller)) return state;
        if (!front || [front.controller isKindOfClass:UINavigationController.class]) front = state;
    }
    return front;
}

static void KyoTokRejectPrivacyAuthentication(KyoTokPrivacyScreen *state) {
    state.leavingAfterFailure = YES;
    UITabBarController *tabs = KyoTokPrivacyTabs(state);
    KyoTokPrivacyBackingOut = YES;
    if (state.panelContainer) {
        [state.panelContainer dismissAnimated:YES completion:nil];
    } else if (!KyoTokContainsInbox(tabs.selectedViewController)) {
        KyoTokLeaveLockedScreen(state.controller);
    }
    // A canceled chat on a locked Inbox tab must not immediately prompt again.
    if (KyoTokContainsPrivateTab(tabs.selectedViewController)) KyoTokSelectPublicTab(tabs);
    KyoTokPrivacyBackingOut = NO;
}

static void KyoTokRequestPrivacyAuthentication(void) {
    if (KyoTokPrivacyBackingOut || KyoTokPrivacyContext ||
        !KyoTokPrivacyLockEnabled() ||
        UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    KyoTokPrivacyScreen *state = KyoTokVisiblePrivacyScreen();
    UIViewController *scope = KyoTokPrivacyScope(state);
    if (!scope || KyoTokAuthorizedScope == scope || state.leavingAfterFailure) return;
    for (UIViewController *parent = state.controller; parent; parent = parent.parentViewController) {
        if (parent.presentedViewController && !parent.presentedViewController.isBeingDismissed) return;
    }

    LAContext *context = [LAContext new];
    UITabBarController *tabs = KyoTokPrivacyTabs(state);
    UITabBarController *scopeTabs = tabs.selectedViewController == scope && KyoTokContainsInbox(scope) ? tabs : nil;
    LAPolicy policy;
    BOOL noDeviceCredential;
    if (!KyoTokAuthenticationPolicy(context, &policy, &noDeviceCredential)) {
        if (noDeviceCredential) {
            KyoTokAuthorizedScope = scope;
            KyoTokAuthorizedTabs = scopeTabs;
            KyoTokUpdatePrivacyCovers();
        } else {
            KyoTokRejectPrivacyAuthentication(state);
        }
        return;
    }

    KyoTokPrivacyContext = context;
    KyoTokAuthenticatingScope = scope;
    KyoTokAuthenticatingTabs = scopeTabs;
    __weak LAContext *weakContext = context;
    [context evaluatePolicy:policy localizedReason:KyoTokTr(@"Открыть «Входящие» и переписку") reply:^(BOOL success, __unused NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            LAContext *evaluated = weakContext;
            if (!evaluated || KyoTokPrivacyContext != evaluated) return;
            UIViewController *requestedScope = KyoTokAuthenticatingScope;
            UITabBarController *requestedTabs = KyoTokAuthenticatingTabs;
            KyoTokPrivacyContext = nil;
            KyoTokAuthenticatingScope = nil;
            KyoTokAuthenticatingTabs = nil;

            KyoTokPrivacyScreen *front = KyoTokVisiblePrivacyScreen();
            if (!front || !requestedScope || KyoTokPrivacyScope(front) != requestedScope ||
                !KyoTokPrivacyLockEnabled()) {
                KyoTokRequestPrivacyAuthentication();
                return;
            }
            if (success) {
                KyoTokAuthorizedScope = requestedScope;
                KyoTokAuthorizedTabs = requestedTabs;
                KyoTokPrivacyCoverForSnapshot = NO;
                KyoTokUpdatePrivacyCovers();
            } else {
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
}

static void KyoTokRelockPrivateSession(void) {
    KyoTokCancelPrivacyAuthentication();
    KyoTokAuthorizedScope = nil;
    KyoTokAuthorizedTabs = nil;
    KyoTokUpdatePrivacyCovers();
}

static void KyoTokPrivacyDidDisappear(UIViewController *controller) {
    KyoTokPrivacyScreen *state = objc_getAssociatedObject(controller, &KyoTokPrivacyScreenKey);
    KyoTokPrivacyWillDisappear(controller);
    state.visible = NO;
    KyoTokUpdatePrivacyCover(state);

    UITabBarController *tabs = KyoTokPrivacyTabs(state);
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *scope = KyoTokAuthorizedScope ?: KyoTokAuthenticatingScope;
        UITabBarController *scopeTabs = KyoTokAuthorizedTabs ?: KyoTokAuthenticatingTabs ?: tabs;
        UIViewController *selected = scopeTabs.selectedViewController;
        BOOL sameInboxTab = scope && scope == selected && KyoTokContainsInbox(selected);
        BOOL mountedInbox = KyoTokContainsInbox(scope) && scope.viewIfLoaded.window && !selected;
        if (scope && !sameInboxTab && !mountedInbox && KyoTokPrivacyScope(KyoTokVisiblePrivacyScreen()) != scope) {
            KyoTokRelockPrivateSession();
        }
        KyoTokRequestPrivacyAuthentication();
    });
}

void KyoTokPrivacyTabSelectionDidChange(TTKTabBarController *controller) {
    UITabBarController *tabs = (UITabBarController *)controller;
    UIViewController *selected = tabs.selectedViewController;
    if (!selected) return;
    if ((tabs == KyoTokAuthorizedTabs && selected != KyoTokAuthorizedScope) ||
        (tabs == KyoTokAuthenticatingTabs && selected != KyoTokAuthenticatingScope)) {
        KyoTokRelockPrivateSession();
    }
}

static void KyoTokPrivacyTabSelectionChanged(UITabBarController *tabs, id selectedTab, BOOL hasExplicitTab, UIViewController *previous) {
    KyoTokRememberPublicTab(tabs);
    BOOL selectionChanged = (previous != tabs.selectedViewController);
    if (hasExplicitTab) {
        KyoTokSyncTabBarSelectionForTab((TTKTabBarController *)tabs, selectedTab, YES);
    } else {
        KyoTokSyncTabBarSelectionCommitted((TTKTabBarController *)tabs, selectionChanged, YES);
    }
    if (selectionChanged) KyoTokRequestPrivacyAuthentication();
}

%group PrivacyLockHooks

%hook TTKTabBarController

- (void)setSelectedIndex:(NSInteger)index {
    UITabBarController *tabs = (UITabBarController *)self;
    KyoTokRememberPublicTab(tabs);
    UIViewController *previous = tabs.selectedViewController;
    %orig(index);
    KyoTokPrivacyTabSelectionChanged(tabs, nil, NO, previous);
}

- (void)setSelectedViewController:(UIViewController *)controller {
    UITabBarController *tabs = (UITabBarController *)self;
    KyoTokRememberPublicTab(tabs);
    UIViewController *previous = tabs.selectedViewController;
    %orig(controller);
    KyoTokPrivacyTabSelectionChanged(tabs, nil, NO, previous);
}

- (void)updateTabStatusWithSelectedTab:(id)tab allowsRepeatSelect:(BOOL)repeat {
    UITabBarController *tabs = (UITabBarController *)self;
    KyoTokRememberPublicTab(tabs);
    UIViewController *previous = tabs.selectedViewController;
    %orig(tab, repeat);
    KyoTokPrivacyTabSelectionChanged(tabs, tab, tab != nil, previous);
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

%hook TTKInboxNavigationController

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

%hook TTKClassifiedNoticeTabController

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

%group PrivacyActivitySwiftHooks
%hook KyoTokClassifiedActivityController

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

%end

void KyoTokInitPrivacyLock(void) {
    KyoTokPrivacyScreens = [NSHashTable weakObjectsHashTable];
    %init(PrivacyLockHooks);
    Class activity = objc_getClass("_TtC16TikTokNoticeImpl32SystemNotificationViewController");
    if (activity) %init(PrivacyActivitySwiftHooks, KyoTokClassifiedActivityController = activity);
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSNotificationName name in @[ UIApplicationWillResignActiveNotification, UISceneWillDeactivateNotification ]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            if (KyoTokAuthorizedScope && !KyoTokPrivacyContext) {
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
            KyoTokRelockPrivateSession();
        }
        KyoTokUpdatePrivacyCovers();
        KyoTokRequestPrivacyAuthentication();
    }];
}
