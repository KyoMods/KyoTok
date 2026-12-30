%config(generator=internal);
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <os/log.h>
#import "KyoTokHooks.h"
#import "KyoTokLiquidSuite.h"
#import "KyoTokUI.h"
#import "KyoTokAuthFix.h"

@interface AWESettingsContainerVC : UIViewController
@end

@interface TTKSettingsBaseViewController : UIViewController
@end

@interface TTKSettingsViewController : UIViewController
@end

static const void *KyoTokSettingsProxyKey = &KyoTokSettingsProxyKey;
static NSString * const KyoTokSettingsCellReuseID = @"KyoTokSettingsCell";

@interface KyoTokSettingsProxy : NSObject <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, weak) id<UITableViewDataSource> originalDataSource;
@property (nonatomic, weak) id<UITableViewDelegate> originalDelegate;
@end

@implementation KyoTokSettingsProxy

- (BOOL)isKyoTokIndexPath:(NSIndexPath *)indexPath {
    return indexPath.section == 0 && indexPath.row == 0;
}

- (NSIndexPath *)adjustedIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0 && indexPath.row > 0) {
        return [NSIndexPath indexPathForRow:indexPath.row - 1 inSection:0];
    }
    return indexPath;
}

- (NSIndexPath *)externalIndexPath:(NSIndexPath *)indexPath {
    if (indexPath && indexPath.section == 0) {
        return [NSIndexPath indexPathForRow:indexPath.row + 1 inSection:0];
    }
    return indexPath;
}

- (BOOL)isWrappedDelegateSelector:(SEL)selector {
    return selector == @selector(tableView:heightForRowAtIndexPath:) ||
           selector == @selector(tableView:estimatedHeightForRowAtIndexPath:) ||
           selector == @selector(tableView:willDisplayCell:forRowAtIndexPath:) ||
           selector == @selector(tableView:didEndDisplayingCell:forRowAtIndexPath:) ||
           selector == @selector(tableView:shouldHighlightRowAtIndexPath:) ||
           selector == @selector(tableView:didHighlightRowAtIndexPath:) ||
           selector == @selector(tableView:didUnhighlightRowAtIndexPath:) ||
           selector == @selector(tableView:willSelectRowAtIndexPath:) ||
           selector == @selector(tableView:didDeselectRowAtIndexPath:) ||
           selector == @selector(tableView:editingStyleForRowAtIndexPath:) ||
           selector == @selector(tableView:accessoryButtonTappedForRowWithIndexPath:);
}

- (BOOL)isWrappedDataSourceSelector:(SEL)selector {
    return selector == @selector(tableView:canEditRowAtIndexPath:);
}

- (BOOL)respondsToSelector:(SEL)aSelector {
    if ([self isWrappedDelegateSelector:aSelector]) {
        return [self.originalDelegate respondsToSelector:aSelector];
    }
    if ([self isWrappedDataSourceSelector:aSelector]) {
        return [self.originalDataSource respondsToSelector:aSelector];
    }
    if ([super respondsToSelector:aSelector]) {
        return YES;
    }
    return [self.originalDelegate respondsToSelector:aSelector] ||
           [self.originalDataSource respondsToSelector:aSelector];
}

- (id)forwardingTargetForSelector:(SEL)aSelector {
    if ([self.originalDelegate respondsToSelector:aSelector]) {
        return self.originalDelegate;
    }
    if ([self.originalDataSource respondsToSelector:aSelector]) {
        return self.originalDataSource;
    }
    return [super forwardingTargetForSelector:aSelector];
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    if ([self.originalDataSource respondsToSelector:@selector(numberOfSectionsInTableView:)]) {
        return [self.originalDataSource numberOfSectionsInTableView:tableView];
    }
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    NSInteger originalCount = 0;
    if ([self.originalDataSource respondsToSelector:@selector(tableView:numberOfRowsInSection:)]) {
        originalCount = [self.originalDataSource tableView:tableView numberOfRowsInSection:section];
    }
    return originalCount + (section == 0 ? 1 : 0);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([self isKyoTokIndexPath:indexPath]) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:KyoTokSettingsCellReuseID];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                                          reuseIdentifier:KyoTokSettingsCellReuseID];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
        UIListContentConfiguration *config = [cell defaultContentConfiguration];
        config.text = @"KyoTok";
        config.image = [UIImage systemImageNamed:@"slider.horizontal.3"];
        cell.contentConfiguration = config;
        return cell;
    }
    NSIndexPath *adjusted = [self adjustedIndexPath:indexPath];
    if ([self.originalDataSource respondsToSelector:@selector(tableView:cellForRowAtIndexPath:)]) {
        return [self.originalDataSource tableView:tableView cellForRowAtIndexPath:adjusted];
    }
    return [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([self isKyoTokIndexPath:indexPath]) {
        return NO;
    }
    return [self.originalDataSource tableView:tableView
                        canEditRowAtIndexPath:[self adjustedIndexPath:indexPath]];
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([self isKyoTokIndexPath:indexPath]) {
        [tableView deselectRowAtIndexPath:indexPath animated:YES];
        [KyoTokGlassPanel present];
        return;
    }
    if ([self.originalDelegate respondsToSelector:@selector(tableView:didSelectRowAtIndexPath:)]) {
        [self.originalDelegate tableView:tableView
                 didSelectRowAtIndexPath:[self adjustedIndexPath:indexPath]];
    }
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([self isKyoTokIndexPath:indexPath]) {
        return 52.0;
    }
    return [self.originalDelegate tableView:tableView
                    heightForRowAtIndexPath:[self adjustedIndexPath:indexPath]];
}

- (CGFloat)tableView:(UITableView *)tableView estimatedHeightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([self isKyoTokIndexPath:indexPath]) {
        return 52.0;
    }
    return [self.originalDelegate tableView:tableView
           estimatedHeightForRowAtIndexPath:[self adjustedIndexPath:indexPath]];
}

- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([self isKyoTokIndexPath:indexPath]) {
        return;
    }
    [self.originalDelegate tableView:tableView
                     willDisplayCell:cell
                   forRowAtIndexPath:[self adjustedIndexPath:indexPath]];
}

- (void)tableView:(UITableView *)tableView didEndDisplayingCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([self isKyoTokIndexPath:indexPath]) {
        return;
    }
    [self.originalDelegate tableView:tableView
                didEndDisplayingCell:cell
                   forRowAtIndexPath:[self adjustedIndexPath:indexPath]];
}

- (BOOL)tableView:(UITableView *)tableView shouldHighlightRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([self isKyoTokIndexPath:indexPath]) {
        return YES;
    }
    return [self.originalDelegate tableView:tableView
              shouldHighlightRowAtIndexPath:[self adjustedIndexPath:indexPath]];
}

- (void)tableView:(UITableView *)tableView didHighlightRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([self isKyoTokIndexPath:indexPath]) {
        return;
    }
    [self.originalDelegate tableView:tableView
          didHighlightRowAtIndexPath:[self adjustedIndexPath:indexPath]];
}

- (void)tableView:(UITableView *)tableView didUnhighlightRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([self isKyoTokIndexPath:indexPath]) {
        return;
    }
    [self.originalDelegate tableView:tableView
        didUnhighlightRowAtIndexPath:[self adjustedIndexPath:indexPath]];
}

- (NSIndexPath *)tableView:(UITableView *)tableView willSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([self isKyoTokIndexPath:indexPath]) {
        return indexPath;
    }
    NSIndexPath *result = [self.originalDelegate tableView:tableView
                                  willSelectRowAtIndexPath:[self adjustedIndexPath:indexPath]];
    return [self externalIndexPath:result];
}

- (void)tableView:(UITableView *)tableView didDeselectRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([self isKyoTokIndexPath:indexPath]) {
        return;
    }
    [self.originalDelegate tableView:tableView
           didDeselectRowAtIndexPath:[self adjustedIndexPath:indexPath]];
}

- (UITableViewCellEditingStyle)tableView:(UITableView *)tableView editingStyleForRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([self isKyoTokIndexPath:indexPath]) {
        return UITableViewCellEditingStyleNone;
    }
    return [self.originalDelegate tableView:tableView
              editingStyleForRowAtIndexPath:[self adjustedIndexPath:indexPath]];
}

- (void)tableView:(UITableView *)tableView accessoryButtonTappedForRowWithIndexPath:(NSIndexPath *)indexPath {
    if ([self isKyoTokIndexPath:indexPath]) {
        return;
    }
    [self.originalDelegate tableView:tableView
        accessoryButtonTappedForRowWithIndexPath:[self adjustedIndexPath:indexPath]];
}

@end

static UITableView *KyoTokFindTableView(UIView *rootView) {
    if (!rootView) return nil;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:rootView];
    NSUInteger head = 0;
    while (head < queue.count) {
        UIView *current = queue[head++];
        if ([current isKindOfClass:[UITableView class]]) {
            return (UITableView *)current;
        }
        [queue addObjectsFromArray:current.subviews];
    }
    return nil;
}

static void KyoTokInjectSettingsRow(UIViewController *controller) {
    if (!controller || !controller.isViewLoaded) return;

    UITableView *tableView = KyoTokFindTableView(controller.view);
    if (!tableView) return;
    if ([tableView.dataSource isKindOfClass:[KyoTokSettingsProxy class]] ||
        [tableView.delegate isKindOfClass:[KyoTokSettingsProxy class]]) {
        return;
    }

    id<UITableViewDataSource> originalDataSource = tableView.dataSource;
    id<UITableViewDelegate> originalDelegate = tableView.delegate;
    if (!originalDataSource) return;
    if ([originalDataSource isKindOfClass:[UITableViewDiffableDataSource class]]) {
        return;
    }

    KyoTokSettingsProxy *proxy = [KyoTokSettingsProxy new];
    proxy.originalDataSource = originalDataSource;
    proxy.originalDelegate = originalDelegate;
    objc_setAssociatedObject(tableView, KyoTokSettingsProxyKey, proxy, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    tableView.dataSource = proxy;
    tableView.delegate = proxy;
    [tableView reloadData];
}

%group SettingsHooks

%hook AWESettingsContainerVC

- (void)viewDidLoad {
    %orig;
    KyoTokInjectSettingsRow(self);
}

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    KyoTokInjectSettingsRow(self);
    KyoTokStyleSettingsViewController(self);
}

- (void)viewDidLayoutSubviews {
    %orig;
    KyoTokStyleSettingsViewController(self);
}

%end

%hook TTKSettingsBaseViewController

- (void)viewDidLoad {
    %orig;
    KyoTokInjectSettingsRow(self);
}

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    KyoTokInjectSettingsRow(self);
    KyoTokStyleSettingsViewController(self);
}

- (void)viewDidLayoutSubviews {
    %orig;
    KyoTokStyleSettingsViewController(self);
}

%end

%hook TTKSettingsViewController

- (void)viewDidLoad {
    %orig;
    KyoTokInjectSettingsRow(self);
}

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    KyoTokInjectSettingsRow(self);
    KyoTokStyleSettingsViewController(self);
}

- (void)viewDidLayoutSubviews {
    %orig;
    KyoTokStyleSettingsViewController(self);
}

%end

%end

%ctor {
    os_log(OS_LOG_DEFAULT, "KyoTok loaded");
    // Re-signing compatibility first: runtime bundle id spoof + keychain/app-group fallbacks.
    // Must run before TikTok reads its identity or starts network work.
    KyoTokInitAuthFix();
    %init(SettingsHooks);
    KyoTokInitFeatureHooks();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [KyoTokGlassPanel install];
    });
}
