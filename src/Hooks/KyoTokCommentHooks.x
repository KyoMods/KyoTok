%config(generator=internal);
#import "KyoTokHooksPrivate.h"

#pragma mark - Private comment interfaces (TikTok 48.3.0)

@interface AWEUserModel : NSObject
- (NSString *)nickname;
- (NSString *)uniqueIDForShow;
- (NSString *)shortID;
@end

@interface KyoTokFullCommentModel : NSObject
- (NSString *)commentID;
- (NSString *)content;
- (NSString *)displayContent;
- (NSString *)commentContentText;
- (NSString *)cleanedContent;
- (NSString *)translatedContent;
- (NSNumber *)diggCount;
- (NSNumber *)buryCount;
- (NSInteger)foldStatus;
- (BOOL)commentFolded;
- (BOOL)ttk_isSelfFolded;
- (BOOL)ttk_isFromFoldRegion;
- (BOOL)foldInCurrentSession;
- (BOOL)ui_hasUnFold;
- (NSNumber *)replyRootFolded;
- (NSArray *)replyComments;
- (AWEUserModel *)author;
@end

@interface AWECommentPanelBaseCell : UITableViewCell
- (id)commentModel;
- (BOOL)shouldShowFoldHintView;
- (void)showFoldHintWithAnimate:(id)animate;
@end

@interface KyoTokCommentTableViewCell : UITableViewCell
- (id)commentModel;
- (void)showFoldHintWithAnimate:(id)animate;
@end

@interface TTKCommentDislikeABTest : NSObject
+ (BOOL)commentDislikeFilterEnable;
@end

@interface TTKCommentListDataController : NSObject
- (instancetype)initWithAwemeModel:(id)awemeModel;
- (NSArray *)dataList;
- (void)setDataList:(NSArray *)dataList;
- (NSArray *)cachedFoldComments;
- (NSDictionary *)subCommentInfoDict;
- (BOOL)hasMore;
- (void)loadMoreCommentsWithInsertIDs:(id)insertIDs
                         lastViewedID:(id)lastViewedID
                                scene:(NSInteger)scene
                           completion:(void (^)(id response, NSError *error))completion;
@end

@interface AWECommentListManager : NSObject
- (id)dataController;
- (NSArray *)dataControllers;
- (NSArray *)dataList;
- (NSDictionary *)subCommentInfoDict;
- (id)commentAtIndexPath:(NSIndexPath *)indexPath;
- (NSIndexPath *)indexPathForCommentID:(NSString *)commentID needCachedSubComments:(BOOL)needCached;
- (NSIndexPath *)getParentIndexPathForComment:(id)comment;
@end

@interface TTKCommentPanelViewController : UIViewController
- (UIView *)listHeaderView;
- (UITableView *)listTableView;
- (AWECommentListManager *)listManager;
- (id)dataService;
- (id)commentListService;
- (id)model;
@end

#pragma mark - Live comment controller & panel registry

static NSHashTable<id> *KyoTokActiveCommentDataControllers(void) {
    static NSHashTable<id> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = [NSHashTable weakObjectsHashTable];
    });
    return table;
}

static NSMutableDictionary<NSString *, NSHashTable *> *KyoTokCommentDCsByAweme(void) {
    static NSMutableDictionary<NSString *, NSHashTable *> *map;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        map = [NSMutableDictionary dictionary];
    });
    return map;
}

static NSString *KyoTokAwemeIDFromObject(id obj) {
    if (!obj) return nil;
    @try {
        if ([obj respondsToSelector:@selector(itemID)]) {
            id v = [obj itemID];
            if ([v isKindOfClass:[NSString class]] && [(NSString *)v length] > 0) return v;
        }
        id aweme = KyoTokReadObjectIvar(obj, "_awemeModel") ?: KyoTokReadObjectIvar(obj, "awemeModel");
        if (aweme && [aweme respondsToSelector:@selector(itemID)]) {
            id v = [aweme itemID];
            if ([v isKindOfClass:[NSString class]] && [(NSString *)v length] > 0) return v;
        }
        id aid = KyoTokReadObjectIvar(obj, "_awemeID") ?: KyoTokReadObjectIvar(obj, "_itemID");
        if ([aid isKindOfClass:[NSString class]] && [(NSString *)aid length] > 0) return aid;
    } @catch (__unused NSException *ex) {}
    return nil;
}

static void KyoTokRegisterCommentDataController(id dc) {
    if (!dc) return;
    KyoTokWeakAdd(KyoTokActiveCommentDataControllers(), dc);
    NSString *aid = KyoTokAwemeIDFromObject(dc);
    if (aid.length > 0) {
        NSMutableDictionary<NSString *, NSHashTable *> *map = KyoTokCommentDCsByAweme();
        @synchronized(map) {
            if (map.count > 24 && !map[aid]) [map removeAllObjects];
            NSHashTable *tbl = map[aid];
            if (!tbl) {
                tbl = [NSHashTable weakObjectsHashTable];
                map[aid] = tbl;
            }
            [tbl addObject:dc];
        }
    }
}

#pragma mark - Helpers

static UIColor *KyoTokCommentAccentColor(void) {
    KyoTokAccentOption *opt = [KyoTokSettings activeAccentOption];
    return [UIColor colorWithRed:opt.red green:opt.green blue:opt.blue alpha:1.0];
}

static NSArray *KyoTokExtractCommentsFromSubInfo(id infoObj) {
    if (!infoObj) return @[];
    if ([infoObj isKindOfClass:[NSArray class]]) return (NSArray *)infoObj;
    if ([infoObj isKindOfClass:[NSSet class]]) return [(NSSet *)infoObj allObjects];
    static const char *const kIvars[] = { "_dataList", "dataList", "_subComments", "subComments", "_list", "list", "_comments", "comments" };
    for (NSUInteger i = 0; i < sizeof(kIvars) / sizeof(kIvars[0]); i++) {
        id arr = KyoTokReadObjectIvar(infoObj, kIvars[i]);
        if ([arr isKindOfClass:[NSArray class]]) return (NSArray *)arr;
    }
    return @[];
}

static NSString *KyoTokCommentAuthorHandle(AWEUserModel *author) {
    if (!author) return @"";
    @try {
        if ([author respondsToSelector:@selector(uniqueIDForShow)]) {
            NSString *u = [author uniqueIDForShow];
            if ([u isKindOfClass:[NSString class]] && u.length > 0) return u;
        }
        if ([author respondsToSelector:@selector(shortID)]) {
            NSString *s = [author shortID];
            if ([s isKindOfClass:[NSString class]] && s.length > 0) return s;
        }
    } @catch (__unused NSException *ex) {}
    return @"";
}

static NSString *KyoTokCommentAuthorName(AWEUserModel *author) {
    if (!author) return KyoTokL(@"Пользователь", @"User");
    @try {
        if ([author respondsToSelector:@selector(nickname)]) {
            NSString *n = [author nickname];
            if ([n isKindOfClass:[NSString class]] && n.length > 0) return n;
        }
    } @catch (__unused NSException *ex) {}
    NSString *h = KyoTokCommentAuthorHandle(author);
    return h.length > 0 ? h : KyoTokL(@"Пользователь", @"User");
}

static NSArray *KyoTokSafeCommentArray(id obj, SEL sel) {
    if (!obj || ![obj respondsToSelector:sel]) return nil;
    @try {
        id res = nil;
        if (sel == @selector(dataList)) res = [(AWECommentListManager *)obj dataList];
        else if (sel == @selector(cachedFoldComments)) res = [(TTKCommentListDataController *)obj cachedFoldComments];
        return [res isKindOfClass:[NSArray class]] ? (NSArray *)res : nil;
    } @catch (__unused NSException *ex) {
        return nil;
    }
}

static id KyoTokResolveCommentDataController(TTKCommentPanelViewController *vc, AWECommentListManager **outMgr) {
    AWECommentListManager *mgr = nil;
    if (vc) {
        @try {
            if ([vc respondsToSelector:@selector(listManager)]) mgr = [vc listManager];
            if (!mgr) mgr = KyoTokReadObjectIvar(vc, "_listManager");
        } @catch (__unused NSException *ex) {}
    }
    if (outMgr) *outMgr = mgr;

    if (mgr) {
        @try {
            id dc = [mgr respondsToSelector:@selector(dataController)] ? [mgr dataController] : KyoTokReadObjectIvar(mgr, "_dataController");
            if (dc) return dc;
        } @catch (__unused NSException *ex) {}
    }

    if (vc) {
        for (NSString *selName in @[ @"dataService", @"commentListService" ]) {
            id svc = nil;
            @try {
                if ([selName isEqualToString:@"dataService"] && [vc respondsToSelector:@selector(dataService)]) {
                    svc = [vc dataService];
                } else if ([selName isEqualToString:@"commentListService"] && [vc respondsToSelector:@selector(commentListService)]) {
                    svc = [vc commentListService];
                }
            } @catch (__unused NSException *ex) {}
            if (!svc) continue;
            static const char *const kDCKeys[] = { "_dataController", "dataController", "_originDataController", "originDataController", "_listManager", "listManager" };
            for (NSUInteger i = 0; i < sizeof(kDCKeys) / sizeof(kDCKeys[0]); i++) {
                id nested = KyoTokReadObjectIvar(svc, kDCKeys[i]);
                if (!nested) continue;
                if ([nested respondsToSelector:@selector(dataList)] || [nested respondsToSelector:@selector(dataSource)]) {
                    return nested;
                }
                id deeper = KyoTokReadObjectIvar(nested, "_dataController");
                if (deeper) return deeper;
            }
            if ([svc respondsToSelector:@selector(dataList)] || [svc respondsToSelector:@selector(originDataController)]) {
                return svc;
            }
        }
        NSString *aid = KyoTokAwemeIDFromObject([vc respondsToSelector:@selector(model)] ? [vc model] : nil);
        if (aid.length > 0) {
            NSMutableDictionary<NSString *, NSHashTable *> *map = KyoTokCommentDCsByAweme();
            @synchronized(map) {
                NSArray *dcs = [map[aid] allObjects];
                if (dcs.count > 0) return dcs.lastObject;
            }
        }
    }

    NSArray *allDCs = KyoTokWeakAll(KyoTokActiveCommentDataControllers());
    return allDCs.lastObject;
}

#pragma mark - In-panel Comment Search Overlay

@interface KyoTokCommentSearchEntry : NSObject
@property (nonatomic, strong) id rawComment;
@property (nonatomic, copy) NSString *commentID;
@property (nonatomic, copy) NSString *parentCommentID;
@property (nonatomic, copy) NSString *authorName;
@property (nonatomic, copy) NSString *authorHandle;
@property (nonatomic, copy) NSString *text;
@property (nonatomic, copy) NSString *translatedText;
@property (nonatomic, assign) NSInteger diggCount;
@property (nonatomic, assign) BOOL isReply;
@property (nonatomic, assign) BOOL wasFolded;
@end

@implementation KyoTokCommentSearchEntry
@end

@interface KyoTokCommentSearchOverlay : UIView <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>
@property (nonatomic, weak) TTKCommentPanelViewController *panelVC;
@property (nonatomic, strong) UITextField *searchField;
@property (nonatomic, strong) UILabel *countBadge;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UILabel *emptyLabel;
@property (nonatomic, strong) UIButton *loadMoreButton;
@property (nonatomic, strong) UIActivityIndicatorView *loadMoreSpinner;
@property (nonatomic, strong) NSArray<KyoTokCommentSearchEntry *> *allEntries;
@property (nonatomic, strong) NSArray<KyoTokCommentSearchEntry *> *filteredEntries;
@property (nonatomic, copy) NSString *currentQuery;
@property (nonatomic, assign) BOOL loadingMore;
@property (nonatomic, copy) void (^onClose)(void);
- (instancetype)initWithPanelVC:(TTKCommentPanelViewController *)panelVC;
- (void)reloadFromPanel;
- (void)focusSearchField;
@end

@implementation KyoTokCommentSearchOverlay

- (instancetype)initWithPanelVC:(TTKCommentPanelViewController *)panelVC {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    _panelVC = panelVC;
    _allEntries = @[];
    _filteredEntries = @[];
    _currentQuery = @"";
    self.clipsToBounds = YES;

    UIVisualEffectView *bgBlur =
        [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark]];
    bgBlur.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    bgBlur.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:bgBlur];

    UIView *scrim = [[UIView alloc] initWithFrame:CGRectZero];
    scrim.backgroundColor = [UIColor colorWithRed:0.06 green:0.065 blue:0.08 alpha:0.68];
    scrim.userInteractionEnabled = NO;
    scrim.translatesAutoresizingMaskIntoConstraints = NO;
    [bgBlur.contentView addSubview:scrim];

    UIView *barWrap = [[UIView alloc] initWithFrame:CGRectZero];
    barWrap.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:barWrap];

    UIView *fieldBox = [[UIView alloc] initWithFrame:CGRectZero];
    fieldBox.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.11];
    fieldBox.layer.cornerCurve = kCACornerCurveContinuous;
    fieldBox.layer.cornerRadius = 18.0;
    fieldBox.layer.borderWidth = 0.5;
    fieldBox.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.16].CGColor;
    fieldBox.clipsToBounds = YES;
    fieldBox.translatesAutoresizingMaskIntoConstraints = NO;
    [barWrap addSubview:fieldBox];

    UIImageSymbolConfiguration *magCfg =
        [UIImageSymbolConfiguration configurationWithPointSize:14.0 weight:UIImageSymbolWeightMedium];
    UIImageView *magIcon =
        [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"magnifyingglass" withConfiguration:magCfg]];
    magIcon.tintColor = [UIColor colorWithWhite:1.0 alpha:0.62];
    magIcon.translatesAutoresizingMaskIntoConstraints = NO;
    [magIcon setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [magIcon setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [fieldBox addSubview:magIcon];

    UITextField *tf = [[UITextField alloc] initWithFrame:CGRectZero];
    tf.delegate = self;
    tf.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightRegular];
    tf.textColor = [UIColor whiteColor];
    tf.tintColor = KyoTokCommentAccentColor();
    tf.attributedPlaceholder = [[NSAttributedString alloc]
        initWithString:KyoTokL(@"Поиск в комментариях…", @"Search comments…")
            attributes:@{ NSForegroundColorAttributeName: [UIColor colorWithWhite:1.0 alpha:0.46] }];
    tf.returnKeyType = UIReturnKeySearch;
    tf.clearButtonMode = UITextFieldViewModeWhileEditing;
    tf.autocorrectionType = UITextAutocorrectionTypeNo;
    tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
    tf.keyboardAppearance = UIKeyboardAppearanceDark;
    tf.translatesAutoresizingMaskIntoConstraints = NO;
    [tf setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [tf setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [tf addTarget:self action:@selector(handleQueryChanged:) forControlEvents:UIControlEventEditingChanged];
    [fieldBox addSubview:tf];
    _searchField = tf;

    UILabel *badge = [[UILabel alloc] initWithFrame:CGRectZero];
    badge.font = [UIFont monospacedDigitSystemFontOfSize:11.5 weight:UIFontWeightSemibold];
    badge.textColor = [UIColor colorWithWhite:1.0 alpha:0.66];
    badge.textAlignment = NSTextAlignmentRight;
    badge.translatesAutoresizingMaskIntoConstraints = NO;
    [badge setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [badge setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [fieldBox addSubview:badge];
    _countBadge = badge;

    UIButton *doneBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [doneBtn setTitle:KyoTokL(@"Готово", @"Done") forState:UIControlStateNormal];
    [doneBtn setTitleColor:KyoTokCommentAccentColor() forState:UIControlStateNormal];
    doneBtn.titleLabel.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightSemibold];
    doneBtn.titleLabel.lineBreakMode = NSLineBreakByClipping;
    doneBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [doneBtn setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [doneBtn setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [doneBtn addTarget:self action:@selector(handleCloseTap) forControlEvents:UIControlEventTouchUpInside];
    [barWrap addSubview:doneBtn];

    UIView *divider = [[UIView alloc] initWithFrame:CGRectZero];
    divider.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.10];
    divider.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:divider];

    UITableView *tv = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    tv.backgroundColor = [UIColor clearColor];
    tv.separatorColor = [UIColor colorWithWhite:1.0 alpha:0.08];
    tv.separatorInset = UIEdgeInsetsMake(0.0, 16.0, 0.0, 16.0);
    tv.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    tv.dataSource = self;
    tv.delegate = self;
    tv.estimatedRowHeight = 68.0;
    tv.rowHeight = UITableViewAutomaticDimension;
    tv.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:tv];
    _tableView = tv;

    UILongPressGestureRecognizer *lp =
        [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleRowLongPress:)];
    lp.minimumPressDuration = 0.42;
    [tv addGestureRecognizer:lp];

    UIView *footer = [[UIView alloc] initWithFrame:CGRectMake(0.0, 0.0, 320.0, 56.0)];
    UIButton *loadBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [loadBtn setTitle:KyoTokL(@"Загрузить ещё комментарии", @"Load More Comments") forState:UIControlStateNormal];
    [loadBtn setTitleColor:KyoTokCommentAccentColor() forState:UIControlStateNormal];
    loadBtn.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightSemibold];
    loadBtn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
    loadBtn.layer.cornerCurve = kCACornerCurveContinuous;
    loadBtn.layer.cornerRadius = 12.0;
    loadBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [loadBtn addTarget:self action:@selector(handleLoadMoreTap) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:loadBtn];
    _loadMoreButton = loadBtn;

    UIActivityIndicatorView *sp =
        [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    sp.color = [UIColor whiteColor];
    sp.hidesWhenStopped = YES;
    sp.translatesAutoresizingMaskIntoConstraints = NO;
    [footer addSubview:sp];
    _loadMoreSpinner = sp;

    [NSLayoutConstraint activateConstraints:@[
        [loadBtn.centerXAnchor constraintEqualToAnchor:footer.centerXAnchor],
        [loadBtn.centerYAnchor constraintEqualToAnchor:footer.centerYAnchor],
        [loadBtn.heightAnchor constraintEqualToConstant:36.0],
        [loadBtn.widthAnchor constraintGreaterThanOrEqualToConstant:220.0],
        [sp.centerXAnchor constraintEqualToAnchor:footer.centerXAnchor],
        [sp.centerYAnchor constraintEqualToAnchor:footer.centerYAnchor],
    ]];
    tv.tableFooterView = footer;

    UILabel *empty = [[UILabel alloc] initWithFrame:CGRectZero];
    empty.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightMedium];
    empty.textColor = [UIColor colorWithWhite:1.0 alpha:0.52];
    empty.textAlignment = NSTextAlignmentCenter;
    empty.numberOfLines = 0;
    empty.hidden = YES;
    empty.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:empty];
    _emptyLabel = empty;

    [NSLayoutConstraint activateConstraints:@[
        [bgBlur.topAnchor constraintEqualToAnchor:self.topAnchor],
        [bgBlur.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [bgBlur.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [bgBlur.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],

        [scrim.topAnchor constraintEqualToAnchor:bgBlur.contentView.topAnchor],
        [scrim.leadingAnchor constraintEqualToAnchor:bgBlur.contentView.leadingAnchor],
        [scrim.trailingAnchor constraintEqualToAnchor:bgBlur.contentView.trailingAnchor],
        [scrim.bottomAnchor constraintEqualToAnchor:bgBlur.contentView.bottomAnchor],

        [barWrap.topAnchor constraintEqualToAnchor:self.topAnchor constant:8.0],
        [barWrap.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:12.0],
        [barWrap.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-14.0],
        [barWrap.heightAnchor constraintEqualToConstant:38.0],

        [doneBtn.trailingAnchor constraintEqualToAnchor:barWrap.trailingAnchor],
        [doneBtn.centerYAnchor constraintEqualToAnchor:barWrap.centerYAnchor],
        [doneBtn.widthAnchor constraintGreaterThanOrEqualToConstant:58.0],

        [fieldBox.topAnchor constraintEqualToAnchor:barWrap.topAnchor],
        [fieldBox.bottomAnchor constraintEqualToAnchor:barWrap.bottomAnchor],
        [fieldBox.leadingAnchor constraintEqualToAnchor:barWrap.leadingAnchor],
        [fieldBox.trailingAnchor constraintEqualToAnchor:doneBtn.leadingAnchor constant:-10.0],

        [magIcon.leadingAnchor constraintEqualToAnchor:fieldBox.leadingAnchor constant:11.0],
        [magIcon.centerYAnchor constraintEqualToAnchor:fieldBox.centerYAnchor],
        [magIcon.widthAnchor constraintEqualToConstant:16.0],
        [magIcon.heightAnchor constraintEqualToConstant:16.0],

        [badge.trailingAnchor constraintEqualToAnchor:fieldBox.trailingAnchor constant:-10.0],
        [badge.centerYAnchor constraintEqualToAnchor:fieldBox.centerYAnchor],

        [tf.leadingAnchor constraintEqualToAnchor:magIcon.trailingAnchor constant:7.0],
        [tf.topAnchor constraintEqualToAnchor:fieldBox.topAnchor],
        [tf.bottomAnchor constraintEqualToAnchor:fieldBox.bottomAnchor],
        [tf.trailingAnchor constraintEqualToAnchor:badge.leadingAnchor constant:-6.0],

        [divider.topAnchor constraintEqualToAnchor:barWrap.bottomAnchor constant:8.0],
        [divider.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [divider.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [divider.heightAnchor constraintEqualToConstant:0.5],

        [tv.topAnchor constraintEqualToAnchor:divider.bottomAnchor],
        [tv.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [tv.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [tv.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],

        [empty.centerXAnchor constraintEqualToAnchor:tv.centerXAnchor],
        [empty.centerYAnchor constraintEqualToAnchor:tv.centerYAnchor constant:-28.0],
        [empty.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:28.0],
        [empty.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-28.0],
    ]];

    [self reloadFromPanel];
    return self;
}

- (void)focusSearchField {
    [self.searchField becomeFirstResponder];
}

- (void)handleCloseTap {
    [self.searchField resignFirstResponder];
    if (self.onClose) self.onClose();
}

- (void)addCommentObject:(id)obj
                 isReply:(BOOL)isReply
                parentID:(NSString *)parentID
                  toList:(NSMutableArray<KyoTokCommentSearchEntry *> *)outList
                 seenIDs:(NSMutableSet<NSString *> *)seenIDs {
    if (!obj) return;
    KyoTokFullCommentModel *c = (KyoTokFullCommentModel *)obj;
    NSString *cid = nil;
    NSString *text = nil;
    NSString *trans = nil;
    NSInteger digg = 0;
    BOOL folded = NO;
    AWEUserModel *author = nil;

    @try {
        if ([c respondsToSelector:@selector(commentID)]) cid = [c commentID];
        if ([c respondsToSelector:@selector(content)]) text = [c content];
        if ((![text isKindOfClass:[NSString class]] || text.length == 0) &&
            [c respondsToSelector:@selector(commentContentText)]) {
            text = [c commentContentText];
        }
        if ((![text isKindOfClass:[NSString class]] || text.length == 0) &&
            [c respondsToSelector:@selector(displayContent)]) {
            text = [c displayContent];
        }
        if ((![text isKindOfClass:[NSString class]] || text.length == 0) &&
            [c respondsToSelector:@selector(cleanedContent)]) {
            text = [c cleanedContent];
        }
        if ([c respondsToSelector:@selector(translatedContent)]) trans = [c translatedContent];
        if ([c respondsToSelector:@selector(diggCount)]) digg = [[c diggCount] integerValue];
        if ([c respondsToSelector:@selector(author)]) author = [c author];
        if ([c respondsToSelector:@selector(foldStatus)]) folded = ([c foldStatus] != 0);
    } @catch (__unused NSException *ex) {
        return;
    }

    if (![text isKindOfClass:[NSString class]]) text = @"";
    if (![trans isKindOfClass:[NSString class]]) trans = @"";
    if (![cid isKindOfClass:[NSString class]]) cid = @"";

    NSString *dedupeKey = cid.length > 0 ? cid : [NSString stringWithFormat:@"%p", obj];
    if (text.length > 0 && ![seenIDs containsObject:dedupeKey]) {
        [seenIDs addObject:dedupeKey];
        KyoTokCommentSearchEntry *entry = [KyoTokCommentSearchEntry new];
        entry.rawComment = obj;
        entry.commentID = cid;
        entry.parentCommentID = parentID ?: @"";
        entry.authorName = KyoTokCommentAuthorName(author);
        entry.authorHandle = KyoTokCommentAuthorHandle(author);
        entry.text = text;
        entry.translatedText = trans;
        entry.diggCount = MAX(0, digg);
        entry.isReply = isReply;
        entry.wasFolded = folded;
        [outList addObject:entry];
    }

    if (!isReply && [c respondsToSelector:@selector(replyComments)]) {
        @try {
            NSArray *replies = [c replyComments];
            if ([replies isKindOfClass:[NSArray class]]) {
                for (id sub in replies) {
                    [self addCommentObject:sub isReply:YES parentID:cid toList:outList seenIDs:seenIDs];
                }
            }
        } @catch (__unused NSException *ex) {}
    }
}

- (void)reloadFromPanel {
    TTKCommentPanelViewController *vc = self.panelVC;
    AWECommentListManager *mgr = nil;
    id dc = KyoTokResolveCommentDataController(vc, &mgr);

    NSMutableArray<KyoTokCommentSearchEntry *> *collected = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];

    @try {
        // 1. Primary listManager / dataController(s) arrays.
        NSArray *mainList = KyoTokSafeCommentArray(mgr, @selector(dataList));
        for (id c in mainList) {
            [self addCommentObject:c isReply:NO parentID:nil toList:collected seenIDs:seen];
        }
        NSArray *dcList = KyoTokSafeCommentArray(dc, @selector(dataList));
        for (id c in dcList) {
            [self addCommentObject:c isReply:NO parentID:nil toList:collected seenIDs:seen];
        }
        if (mgr && [mgr respondsToSelector:@selector(dataControllers)]) {
            NSArray *dcs = [mgr dataControllers];
            if ([dcs isKindOfClass:[NSArray class]]) {
                for (id extraDC in dcs) {
                    if (extraDC == dc) continue;
                    for (id c in KyoTokSafeCommentArray(extraDC, @selector(dataList))) {
                        [self addCommentObject:c isReply:NO parentID:nil toList:collected seenIDs:seen];
                    }
                    for (id c in KyoTokSafeCommentArray(extraDC, @selector(cachedFoldComments))) {
                        [self addCommentObject:c isReply:NO parentID:nil toList:collected seenIDs:seen];
                    }
                }
            }
        }
        if (dc && [dc respondsToSelector:@selector(dataSource)]) {
            id ds = [dc valueForKey:@"dataSource"];
            if ([ds isKindOfClass:[NSArray class]]) {
                for (id c in (NSArray *)ds) {
                    [self addCommentObject:c isReply:NO parentID:nil toList:collected seenIDs:seen];
                }
            }
        }
        NSArray *folded = KyoTokSafeCommentArray(dc, @selector(cachedFoldComments));
        for (id c in folded) {
            [self addCommentObject:c isReply:NO parentID:nil toList:collected seenIDs:seen];
        }

        // 2. Sub-comment dictionary (replies).
        NSDictionary *subDict = (mgr && [mgr respondsToSelector:@selector(subCommentInfoDict)]) ? [mgr subCommentInfoDict] : nil;
        if (![subDict isKindOfClass:[NSDictionary class]] && dc && [dc respondsToSelector:@selector(subCommentInfoDict)]) {
            subDict = [(TTKCommentListDataController *)dc subCommentInfoDict];
        }
        if ([subDict isKindOfClass:[NSDictionary class]]) {
            [subDict enumerateKeysAndObjectsUsingBlock:^(id key, id infoObj, BOOL *stop) {
                NSString *parentCID = [key isKindOfClass:[NSString class]] ? key : @"";
                for (id sub in KyoTokExtractCommentsFromSubInfo(infoObj)) {
                    [self addCommentObject:sub isReply:YES parentID:parentCID toList:collected seenIDs:seen];
                }
            }];
        }

        // 3. Fallback walk across listTableView rows via listManager.commentAtIndexPath:
        UITableView *tv = (vc && [vc respondsToSelector:@selector(listTableView)]) ? [vc listTableView] : nil;
        if (mgr && tv && [mgr respondsToSelector:@selector(commentAtIndexPath:)]) {
            NSInteger sections = [tv numberOfSections];
            for (NSInteger s = 0; s < MIN(sections, 250); s++) {
                NSInteger rows = [tv numberOfRowsInSection:s];
                for (NSInteger r = 0; r < MIN(rows, 80); r++) {
                    NSIndexPath *ip = [NSIndexPath indexPathForRow:r inSection:s];
                    id c = [mgr commentAtIndexPath:ip];
                    if (c) {
                        [self addCommentObject:c isReply:(r > 0) parentID:nil toList:collected seenIDs:seen];
                    }
                }
            }
        }

        // 4. Last-resort fallback: visible cells' commentModel getter / boundCommentModel / model ivar.
        if (collected.count == 0 && tv) {
            for (UITableViewCell *cell in tv.visibleCells) {
                id model = nil;
                if ([cell respondsToSelector:@selector(commentModel)]) {
                    model = [(AWECommentPanelBaseCell *)cell commentModel];
                }
                if (!model) {
                    model = KyoTokReadObjectIvar(cell, "boundCommentModel")
                        ?: KyoTokReadObjectIvar(cell, "_commentModel")
                        ?: KyoTokReadObjectIvar(cell, "commentModel")
                        ?: KyoTokReadObjectIvar(cell, "_model")
                        ?: KyoTokReadObjectIvar(cell, "model");
                }
                if (model) {
                    [self addCommentObject:model isReply:NO parentID:nil toList:collected seenIDs:seen];
                }
            }
        }
    } @catch (__unused NSException *ex) {}

    os_log(OS_LOG_DEFAULT, "KyoTok commentSearch collected=%lu mgr=%{public}@ dc=%{public}@",
           (unsigned long)collected.count,
           mgr ? NSStringFromClass([mgr class]) : @"nil",
           dc ? NSStringFromClass([dc class]) : @"nil");

    self.allEntries = [collected copy];
    BOOL canLoadMore = (dc && [dc respondsToSelector:@selector(hasMore)] && [(TTKCommentListDataController *)dc hasMore]);
    self.loadMoreButton.hidden = !canLoadMore || self.loadingMore;
    self.tableView.tableFooterView.hidden = !canLoadMore && !self.loadingMore;
    [self applyFilter];
}

- (void)handleQueryChanged:(UITextField *)tf {
    self.currentQuery = tf.text ?: @"";
    [self applyFilter];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

- (void)applyFilter {
    NSString *trimmed = [self.currentQuery stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) {
        self.filteredEntries = self.allEntries;
        self.countBadge.text = [NSString stringWithFormat:@"%lu", (unsigned long)self.allEntries.count];
    } else {
        NSStringCompareOptions opts = NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch;
        NSMutableArray<KyoTokCommentSearchEntry *> *matches = [NSMutableArray array];
        for (KyoTokCommentSearchEntry *e in self.allEntries) {
            BOOL hit = ([e.text rangeOfString:trimmed options:opts].location != NSNotFound) ||
                       (e.translatedText.length > 0 && [e.translatedText rangeOfString:trimmed options:opts].location != NSNotFound) ||
                       ([e.authorName rangeOfString:trimmed options:opts].location != NSNotFound) ||
                       (e.authorHandle.length > 0 && [e.authorHandle rangeOfString:trimmed options:opts].location != NSNotFound);
            if (hit) [matches addObject:e];
        }
        self.filteredEntries = [matches copy];
        self.countBadge.text = [NSString stringWithFormat:@"%lu/%lu",
                                (unsigned long)self.filteredEntries.count,
                                (unsigned long)self.allEntries.count];
    }

    if (self.filteredEntries.count == 0) {
        self.emptyLabel.hidden = NO;
        self.emptyLabel.text = trimmed.length > 0
            ? [NSString stringWithFormat:KyoTokL(@"По запросу «%@» ничего не найдено.\nПопробуй загрузить ещё комментарии ниже.",
                                                 @"No matches for “%@”.\nTry loading more comments below."), trimmed]
            : KyoTokL(@"Пока нет загруженных комментариев.", @"No loaded comments yet.");
    } else {
        self.emptyLabel.hidden = YES;
    }
    [self.tableView reloadData];
}

- (void)handleLoadMoreTap {
    if (self.loadingMore) return;
    TTKCommentPanelViewController *vc = self.panelVC;
    id dc = KyoTokResolveCommentDataController(vc, NULL);
    if (!dc || ![dc respondsToSelector:@selector(loadMoreCommentsWithInsertIDs:lastViewedID:scene:completion:)]) {
        return;
    }
    self.loadingMore = YES;
    self.loadMoreButton.hidden = YES;
    [self.loadMoreSpinner startAnimating];
    __weak KyoTokCommentSearchOverlay *weakSelf = self;
    @try {
        [(TTKCommentListDataController *)dc loadMoreCommentsWithInsertIDs:nil lastViewedID:nil scene:0 completion:^(id response, NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                KyoTokCommentSearchOverlay *s = weakSelf;
                if (!s) return;
                s.loadingMore = NO;
                [s.loadMoreSpinner stopAnimating];
                [s reloadFromPanel];
            });
        }];
    } @catch (__unused NSException *ex) {
        self.loadingMore = NO;
        [self.loadMoreSpinner stopAnimating];
        self.loadMoreButton.hidden = NO;
    }
}

- (NSAttributedString *)highlightedString:(NSString *)source query:(NSString *)query baseColor:(UIColor *)baseColor font:(UIFont *)font {
    NSMutableAttributedString *attr = [[NSMutableAttributedString alloc]
        initWithString:(source ?: @"")
            attributes:@{ NSFontAttributeName: font, NSForegroundColorAttributeName: baseColor }];
    NSString *trimmed = [query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0 || source.length == 0) return attr;

    UIColor *accent = KyoTokCommentAccentColor();
    NSStringCompareOptions opts = NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch;
    NSRange searchRange = NSMakeRange(0, source.length);
    while (searchRange.location < source.length) {
        NSRange found = [source rangeOfString:trimmed options:opts range:searchRange];
        if (found.location == NSNotFound) break;
        [attr addAttributes:@{
            NSBackgroundColorAttributeName: [accent colorWithAlphaComponent:0.28],
            NSForegroundColorAttributeName: [UIColor whiteColor],
        } range:found];
        NSUInteger next = NSMaxRange(found);
        searchRange = NSMakeRange(next, source.length - next);
    }
    return attr;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.filteredEntries.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *const kReuse = @"KyoTokCommentSearchCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kReuse];
    UILabel *metaLbl = nil;
    UILabel *bodyLbl = nil;
    UILabel *likeLbl = nil;

    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:kReuse];
        cell.backgroundColor = [UIColor clearColor];
        UIView *selBg = [UIView new];
        selBg.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
        cell.selectedBackgroundView = selBg;

        metaLbl = [[UILabel alloc] initWithFrame:CGRectZero];
        metaLbl.tag = 101;
        metaLbl.numberOfLines = 1;
        metaLbl.translatesAutoresizingMaskIntoConstraints = NO;

        likeLbl = [[UILabel alloc] initWithFrame:CGRectZero];
        likeLbl.tag = 102;
        likeLbl.font = [UIFont monospacedDigitSystemFontOfSize:11.5 weight:UIFontWeightMedium];
        likeLbl.textColor = [UIColor colorWithWhite:1.0 alpha:0.48];
        likeLbl.textAlignment = NSTextAlignmentRight;
        likeLbl.translatesAutoresizingMaskIntoConstraints = NO;
        [likeLbl setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

        bodyLbl = [[UILabel alloc] initWithFrame:CGRectZero];
        bodyLbl.tag = 103;
        bodyLbl.numberOfLines = 0;
        bodyLbl.translatesAutoresizingMaskIntoConstraints = NO;

        [cell.contentView addSubview:metaLbl];
        [cell.contentView addSubview:likeLbl];
        [cell.contentView addSubview:bodyLbl];

        [NSLayoutConstraint activateConstraints:@[
            [metaLbl.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:10.0],
            [metaLbl.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16.0],
            [metaLbl.trailingAnchor constraintLessThanOrEqualToAnchor:likeLbl.leadingAnchor constant:-8.0],

            [likeLbl.centerYAnchor constraintEqualToAnchor:metaLbl.centerYAnchor],
            [likeLbl.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-16.0],

            [bodyLbl.topAnchor constraintEqualToAnchor:metaLbl.bottomAnchor constant:3.0],
            [bodyLbl.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16.0],
            [bodyLbl.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-16.0],
            [bodyLbl.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-10.0],
        ]];
    } else {
        metaLbl = (UILabel *)[cell.contentView viewWithTag:101];
        likeLbl = (UILabel *)[cell.contentView viewWithTag:102];
        bodyLbl = (UILabel *)[cell.contentView viewWithTag:103];
    }

    KyoTokCommentSearchEntry *entry = self.filteredEntries[(NSUInteger)indexPath.row];
    NSMutableString *meta = [NSMutableString stringWithString:entry.authorName];
    if (entry.authorHandle.length > 0 && ![entry.authorHandle isEqualToString:entry.authorName]) {
        [meta appendFormat:@" @%@", entry.authorHandle];
    }
    if (entry.isReply) [meta appendString:KyoTokL(@" · ↳ ответ", @" · ↳ reply")];

    metaLbl.attributedText = [self highlightedString:meta
                                               query:self.currentQuery
                                           baseColor:[UIColor colorWithWhite:1.0 alpha:0.62]
                                                font:[UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold]];
    bodyLbl.attributedText = [self highlightedString:entry.text
                                               query:self.currentQuery
                                           baseColor:[UIColor colorWithWhite:1.0 alpha:0.94]
                                                font:[UIFont systemFontOfSize:14.0 weight:UIFontWeightRegular]];
    likeLbl.text = entry.diggCount > 0 ? [NSString stringWithFormat:@"♥ %@", KyoTokFormatExactNumber(entry.diggCount)] : @"";
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    KyoTokCommentSearchEntry *entry = self.filteredEntries[(NSUInteger)indexPath.row];
    TTKCommentPanelViewController *vc = self.panelVC;
    UITableView *targetTV = (vc && [vc respondsToSelector:@selector(listTableView)]) ? [vc listTableView] : nil;
    AWECommentListManager *mgr = nil;
    KyoTokResolveCommentDataController(vc, &mgr);

    NSIndexPath *destPath = nil;
    @try {
        if (mgr && entry.commentID.length > 0 &&
            [mgr respondsToSelector:@selector(indexPathForCommentID:needCachedSubComments:)]) {
            destPath = [mgr indexPathForCommentID:entry.commentID needCachedSubComments:YES];
        }
        if (!destPath && mgr && entry.isReply && entry.parentCommentID.length > 0 &&
            [mgr respondsToSelector:@selector(indexPathForCommentID:needCachedSubComments:)]) {
            destPath = [mgr indexPathForCommentID:entry.parentCommentID needCachedSubComments:YES];
        }
        if (!destPath && mgr && entry.rawComment && [mgr respondsToSelector:@selector(getParentIndexPathForComment:)]) {
            destPath = [mgr getParentIndexPathForComment:entry.rawComment];
        }
    } @catch (__unused NSException *ex) {}

    [self handleCloseTap];
    if (targetTV && destPath &&
        destPath.section < [targetTV numberOfSections] &&
        destPath.row < [targetTV numberOfRowsInSection:destPath.section]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [targetTV scrollToRowAtIndexPath:destPath atScrollPosition:UITableViewScrollPositionMiddle animated:YES];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.28 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                UITableViewCell *cell = [targetTV cellForRowAtIndexPath:destPath];
                if (!cell) return;
                UIView *flash = [[UIView alloc] initWithFrame:cell.bounds];
                flash.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
                flash.backgroundColor = [KyoTokCommentAccentColor() colorWithAlphaComponent:0.22];
                flash.userInteractionEnabled = NO;
                flash.alpha = 0.0;
                [cell addSubview:flash];
                [UIView animateWithDuration:0.18 animations:^{
                    flash.alpha = 1.0;
                } completion:^(BOOL finished) {
                    [UIView animateWithDuration:0.55 delay:0.35 options:UIViewAnimationOptionCurveEaseOut animations:^{
                        flash.alpha = 0.0;
                    } completion:^(BOOL done) {
                        [flash removeFromSuperview];
                    }];
                }];
            });
        });
    } else if (entry.text.length > 0) {
        UIPasteboard.generalPasteboard.string = entry.text;
        [KyoTokGlassPanel showToast:KyoTokL(@"Комментарий скопирован", @"Comment copied")];
    }
}

- (void)handleRowLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    CGPoint pt = [gr locationInView:self.tableView];
    NSIndexPath *ip = [self.tableView indexPathForRowAtPoint:pt];
    if (!ip || ip.row < 0 || ip.row >= (NSInteger)self.filteredEntries.count) return;
    KyoTokCommentSearchEntry *entry = self.filteredEntries[(NSUInteger)ip.row];
    if (entry.text.length > 0) {
        UIPasteboard.generalPasteboard.string = entry.text;
        UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
        [h impactOccurred];
        [KyoTokGlassPanel showToast:KyoTokL(@"Комментарий скопирован", @"Comment copied")];
    }
}

@end

#pragma mark - Show Disliked Comments Hooks (minimal — only unmask disliked text, never hijack normal rows)

%group ShowDislikedCommentsHooks

%hook TTKCommentDislikeABTest

+ (BOOL)commentDislikeFilterEnable {
    if ([KyoTokSettings boolForKey:@"show_disliked_comments"]) return NO;
    return %orig;
}

%end

%hook KyoTokFullCommentModel

- (BOOL)commentFolded {
    if ([KyoTokSettings boolForKey:@"show_disliked_comments"]) return NO;
    return %orig;
}

- (NSInteger)foldStatus {
    if ([KyoTokSettings boolForKey:@"show_disliked_comments"]) return 0;
    return %orig;
}

- (BOOL)ttk_isSelfFolded {
    if ([KyoTokSettings boolForKey:@"show_disliked_comments"]) return NO;
    return %orig;
}

- (BOOL)foldInCurrentSession {
    if ([KyoTokSettings boolForKey:@"show_disliked_comments"]) return NO;
    return %orig;
}

- (BOOL)ui_hasUnFold {
    if ([KyoTokSettings boolForKey:@"show_disliked_comments"]) return YES;
    return %orig;
}

- (NSNumber *)replyRootFolded {
    if ([KyoTokSettings boolForKey:@"show_disliked_comments"]) return @0;
    return %orig;
}

%end

%hook AWECommentPanelBaseCell

- (BOOL)shouldShowFoldHintView {
    if ([KyoTokSettings boolForKey:@"show_disliked_comments"]) return NO;
    return %orig;
}

- (void)showFoldHintWithAnimate:(id)animate {
    if ([KyoTokSettings boolForKey:@"show_disliked_comments"]) return;
    %orig(animate);
}

%end

%hook KyoTokCommentTableViewCell

- (void)showFoldHintWithAnimate:(id)animate {
    if ([KyoTokSettings boolForKey:@"show_disliked_comments"]) return;
    %orig(animate);
}

%end

%end

#pragma mark - Comment Data Controller Registry Hooks (for Search)

%group CommentDataRegistryHooks

%hook TTKCommentListDataController

- (instancetype)initWithAwemeModel:(id)awemeModel {
    id res = %orig(awemeModel);
    if (res) KyoTokRegisterCommentDataController(res);
    return res;
}

- (void)setDataList:(NSArray *)dataList {
    KyoTokRegisterCommentDataController(self);
    %orig(dataList);
}

%end

%end

#pragma mark - Comment Search Panel Button Hooks

static const void *KyoTokCommentSearchBtnKey = &KyoTokCommentSearchBtnKey;
static const void *KyoTokCommentSearchOverlayKey = &KyoTokCommentSearchOverlayKey;

static void KyoTokUpdateCommentSearchButton(TTKCommentPanelViewController *vc) {
    if (!vc || !vc.isViewLoaded) return;
    BOOL enabled = [KyoTokSettings boolForKey:@"comment_search"];
    UIButton *btn = objc_getAssociatedObject(vc, KyoTokCommentSearchBtnKey);
    KyoTokCommentSearchOverlay *overlay = objc_getAssociatedObject(vc, KyoTokCommentSearchOverlayKey);

    if (!enabled) {
        btn.hidden = YES;
        if (overlay) {
            [overlay removeFromSuperview];
            objc_setAssociatedObject(vc, KyoTokCommentSearchOverlayKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return;
    }

    UIView *header = [vc respondsToSelector:@selector(listHeaderView)] ? [vc listHeaderView] : nil;
    if (!header || header.hidden || CGRectGetHeight(header.bounds) < 28.0) {
        btn.hidden = YES;
        return;
    }

    if (!btn) {
        btn = [UIButton buttonWithType:UIButtonTypeCustom];
        UIImageSymbolConfiguration *cfg =
            [UIImageSymbolConfiguration configurationWithPointSize:14.0 weight:UIImageSymbolWeightSemibold];
        [btn setImage:[UIImage systemImageNamed:@"magnifyingglass" withConfiguration:cfg] forState:UIControlStateNormal];
        btn.tintColor = [UIColor whiteColor];
        btn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14];
        btn.layer.cornerRadius = 14.0;
        btn.layer.borderWidth = 0.5;
        btn.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.18].CGColor;
        btn.accessibilityLabel = KyoTokL(@"Поиск по комментариям", @"Search comments");
        [btn addTarget:vc action:@selector(kyotok_toggleCommentSearch) forControlEvents:UIControlEventTouchUpInside];
        objc_setAssociatedObject(vc, KyoTokCommentSearchBtnKey, btn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    if (btn.superview != vc.view) {
        [vc.view addSubview:btn];
    }

    CGRect headerRect = [vc.view convertRect:header.bounds fromView:header];
    CGFloat btnSize = 28.0;
    CGFloat x = CGRectGetMaxX(headerRect) - 16.0 - 32.0 - 8.0 - btnSize;
    CGFloat y = CGRectGetMinY(headerRect) + 14.0;

    UIView *closeBtn = KyoTokReadObjectIvar(header, "_closeBtn");
    if ([closeBtn isKindOfClass:[UIView class]] && !closeBtn.hidden && CGRectGetWidth(closeBtn.bounds) > 8.0) {
        CGRect closeRect = [vc.view convertRect:closeBtn.bounds fromView:closeBtn];
        x = CGRectGetMinX(closeRect) - 8.0 - btnSize;
        y = CGRectGetMidY(closeRect) - btnSize * 0.5;
    }

    btn.frame = CGRectMake(floor(x), floor(y), btnSize, btnSize);
    btn.hidden = NO;
    [vc.view bringSubviewToFront:btn];

    if (overlay && overlay.superview == vc.view) {
        CGFloat topY = CGRectGetMaxY(headerRect);
        overlay.frame = CGRectMake(0.0, topY, CGRectGetWidth(vc.view.bounds), MAX(0.0, CGRectGetHeight(vc.view.bounds) - topY));
        [vc.view bringSubviewToFront:overlay];
    }
}

%group CommentSearchHooks

%hook TTKCommentPanelViewController

- (void)viewDidLayoutSubviews {
    %orig;
    KyoTokUpdateCommentSearchButton(self);
}

- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    KyoTokUpdateCommentSearchButton(self);
}

- (void)viewWillDisappear:(BOOL)animated {
    %orig(animated);
    KyoTokCommentSearchOverlay *overlay = objc_getAssociatedObject(self, KyoTokCommentSearchOverlayKey);
    if (overlay) {
        [overlay removeFromSuperview];
        objc_setAssociatedObject(self, KyoTokCommentSearchOverlayKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

%new(v@:)
- (void)kyotok_toggleCommentSearch {
    KyoTokCommentSearchOverlay *existing = objc_getAssociatedObject(self, KyoTokCommentSearchOverlayKey);
    if (existing) {
        [UIView animateWithDuration:0.18 animations:^{
            existing.alpha = 0.0;
        } completion:^(BOOL finished) {
            [existing removeFromSuperview];
        }];
        objc_setAssociatedObject(self, KyoTokCommentSearchOverlayKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }

    UIView *header = [self respondsToSelector:@selector(listHeaderView)] ? [self listHeaderView] : nil;
    CGFloat topY = header ? CGRectGetMaxY([self.view convertRect:header.bounds fromView:header]) : 56.0;
    KyoTokCommentSearchOverlay *overlay = [[KyoTokCommentSearchOverlay alloc] initWithPanelVC:self];
    overlay.frame = CGRectMake(0.0, topY, CGRectGetWidth(self.view.bounds), MAX(0.0, CGRectGetHeight(self.view.bounds) - topY));
    overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    overlay.alpha = 0.0;

    __weak TTKCommentPanelViewController *weakSelf = self;
    overlay.onClose = ^{
        TTKCommentPanelViewController *s = weakSelf;
        if (!s) return;
        KyoTokCommentSearchOverlay *ov = objc_getAssociatedObject(s, KyoTokCommentSearchOverlayKey);
        if (!ov) return;
        objc_setAssociatedObject(s, KyoTokCommentSearchOverlayKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [UIView animateWithDuration:0.18 animations:^{
            ov.alpha = 0.0;
        } completion:^(BOOL finished) {
            [ov removeFromSuperview];
        }];
    };

    objc_setAssociatedObject(self, KyoTokCommentSearchOverlayKey, overlay, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [self.view addSubview:overlay];
    [UIView animateWithDuration:0.20 animations:^{
        overlay.alpha = 1.0;
    } completion:^(BOOL finished) {
        [overlay focusSearchField];
    }];
}

%end

%end

void KyoTokInitCommentHooks(void) {
    Class commentModelCls = objc_getClass("AWECommentModel");
    Class commentTableCellCls = objc_getClass("_TtC17TikTokCommentImpl23TTKCommentTableViewCell");
    if (commentModelCls &&
        objc_getClass("TTKCommentDislikeABTest") &&
        objc_getClass("AWECommentPanelBaseCell") &&
        commentTableCellCls) {
        %init(ShowDislikedCommentsHooks,
              KyoTokFullCommentModel = commentModelCls,
              KyoTokCommentTableViewCell = commentTableCellCls);
    }
    if (objc_getClass("TTKCommentListDataController")) {
        %init(CommentDataRegistryHooks);
    }
    if (objc_getClass("TTKCommentPanelViewController")) {
        %init(CommentSearchHooks);
    }
}
