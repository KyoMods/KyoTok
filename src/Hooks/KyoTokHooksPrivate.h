#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <StoreKit/StoreKit.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <math.h>
#import <objc/runtime.h>
#import <os/lock.h>
#import <os/log.h>
#import "KyoTokHooks.h"
#import "KyoTokLiquidSuite.h"
#import "KyoTokSettings.h"
#import "KyoTokUI.h"

#pragma mark - Forward declarations for TikTok 48.2.0 classes

@interface AWEAwemeStatisticsModel : NSObject
- (NSNumber *)diggCount;
- (NSNumber *)commentCount;
- (NSNumber *)favoriteCount;
- (NSNumber *)shareCount;
@end

@interface AWEAwemeStatusModel : NSObject
- (BOOL)deleted;
- (BOOL)isProhibited;
- (BOOL)isPrivate;
- (BOOL)isSelfSeeing;
- (BOOL)isNotPublic;
@end

@interface TTKUpvoteInfo : NSObject
- (BOOL)userUpvoted;
- (void)setUserUpvoted:(BOOL)upvoted;
@end

@interface AWEUserModel : NSObject
- (NSString *)secUserID;
- (NSString *)userID;
- (NSString *)uid;
- (NSString *)nickname;
- (NSString *)uniqueID;
- (NSString *)uniqueIDForShow;
- (NSString *)shortID;
@end

@interface AWEUserService : NSObject
+ (instancetype)sharedService;
- (AWEUserModel *)currentLoginUser;
@end

@class AWEVideoModel, AWEMusicModel, AWEPhotoAlbumModel, AWEURLModel;

@interface AWEAwemeModel : NSObject
- (BOOL)isAds;
- (BOOL)isAdsOrPseudoAds;
- (BOOL)isSoftAds;
- (BOOL)hasAd;
- (BOOL)isCPCAd;
- (BOOL)isNoAccountAd;
- (BOOL)isTTLiveTopview;
- (id)adInfo;
- (id)originAdInfo;
- (id)adOrPseudoAdModel;
- (NSString *)cidForAdsOrPseudoAds;
- (BOOL)canAwesomeSplashShow;
- (BOOL)isLive;
- (NSInteger)awemeType;
- (BOOL)preventDownload;
- (BOOL)enableHDR;
- (BOOL)isHDR;
- (BOOL)isHDR:(BOOL)arg;
- (BOOL)userDigged;
- (void)setUserDigged:(BOOL)digged;
- (NSString *)itemID;
- (NSString *)originItemId;
- (AWEUserModel *)author;
- (AWEAwemeStatusModel *)status;
- (TTKUpvoteInfo *)upvoteInfo;
- (BOOL)isDraft;
- (BOOL)isStory;
- (BOOL)isTikTokStory;
- (BOOL)isStoryCard;
- (BOOL)isStoryEntrance;
- (BOOL)isStoryPublishing;
- (BOOL)isStoryPublishFailed;
- (BOOL)now_isPublishFailed;
- (AWEAwemeStatisticsModel *)statistics;
- (NSString *)descriptionString;
- (NSArray *)challengeList;
- (AWEVideoModel *)video;
- (AWEMusicModel *)music;
- (AWEMusicModel *)addedSoundMusicInfo;
- (BOOL)musicIsMutedDueToCopyrightViolation;
- (BOOL)isPhotoClip;
- (AWEPhotoAlbumModel *)photoAlbum;
- (NSArray *)images;
- (NSArray *)i18nAnchors;
- (id)productData;
- (id)productInfo;
- (id)ecPromotionDealInfo;
- (id)ecContentSellingPoint;
- (id)ecImageProductListMap;
- (id)promoteTagInfo;
- (id)boostTagInfo;
- (id)surveyInfo;
- (id)realSurveyInfo;
- (id)onboardingSurvey;
- (id)personalizedOnboardingSurvey;
- (NSString *)surveyKey;
- (BOOL)isCampaignShareCard;
- (BOOL)isUserRecommendBigCard;
- (id)revealStoryPromoCardInfo;
- (NSString *)shareURL;
@end

@interface AWEAwesomeSplashManager : NSObject
@end

@interface AWESplashManager : NSObject
@end

@interface BDASplashManager : NSObject
@end

@interface TTAdSplashUDPManager : NSObject
@end

@interface KyoTokTopviewPlayerPreloadManager : NSObject
@end

@interface AWEConcernCardModel : NSObject
- (AWEAwemeModel *)aweme;
- (double)adLearnMoreViewHeight;
- (double)adLabelViewHeight;
@end

@interface AWESmartFeedDataController : NSObject
- (id)dataSource;
- (void)setDataSource:(id)dataSource;
@end

@interface TTKFriendsFeedItemModel : NSObject
- (AWEAwemeModel *)aweme;
@end

@interface TTKFriendsFeedDataController : NSObject
- (id)dataSource;
- (void)setDataSource:(id)dataSource;
@end

@interface TTKFeedBaseDataController : NSObject
- (id)dataSource;
- (void)setDataSource:(id)dataSource;
@end

@interface AWEVideoModel : NSObject
- (id)HDRBitrateModels;
- (double)durationS;
- (NSNumber *)duration;
- (NSNumber *)realDuration;
- (AWEURLModel *)playURL;
- (AWEURLModel *)downloadURL;
- (AWEURLModel *)downloadNoWatermarkURL;
- (AWEURLModel *)h264URL;
- (AWEURLModel *)h264DownloadURL;
- (NSArray *)bitrateModels;
- (NSArray *)SDRBitrateModels;
- (NSNumber *)width;
- (NSNumber *)height;
@end

@interface AWEVideoBSModel : NSObject
- (AWEURLModel *)playAddr;
- (NSString *)codec;
- (long long)fileSize;
- (NSString *)fileID;
- (NSInteger)bitrate;
- (NSInteger)width;
- (NSInteger)height;
@end

@interface AWEPhotoAlbumPhoto : NSObject
- (id)originPhotoURL;
- (id)translatedOriginPhotoURL;
- (id)thumbnailPhotoURL;
@end

@interface AWEPhotoAlbumModel : NSObject
- (NSArray<AWEPhotoAlbumPhoto *> *)photos;
- (NSInteger)currentIndex;
@end

@interface AWEImageInfo : NSObject
- (id)large;
- (id)thumb;
@end

@interface AWEI18nAnchorModel : NSObject
- (BOOL)ec_isExpandProductAnchor;
- (NSString *)mostRelevantProductId;
- (NSInteger)type;
- (NSString *)anchorName;
- (NSString *)keyword;
- (NSString *)schema;
- (NSString *)url;
- (NSString *)anchorDescription;
@end

@interface AWEMusicModel : NSObject
- (NSString *)musicID;
- (NSString *)musicName;
- (NSString *)authorName;
- (AWEURLModel *)playURL;
- (BOOL)preventDownload;
- (id)fullSongPlayURL;
@end

@interface AWEChallengeModel : NSObject
- (NSString *)challengeName;
@end

@interface AWEHotListDataController : NSObject
- (id)dataSource;
- (void)setDataSource:(id)dataSource;
@end

@interface TTKFeedTableViewService : NSObject
- (UITableView *)tableView;
- (NSInteger)currentPlayIndex;
- (void)scrollToRowAtIndexPath:(NSIndexPath *)indexPath
              atScrollPosition:(UITableViewScrollPosition)scrollPosition
                      animated:(BOOL)animated;
@end

@interface AWENewFeedTableViewController : UIViewController
- (void)reload;
- (void)animatedRefreshWithCompletion:(void (^)(void))completion;
- (BOOL)canRefresh;
- (BOOL)isCurrentFeedVCEqualsSelf;
- (id)dataController;
- (TTKFeedTableViewService *)tableViewService;
- (UITableView *)tableView;
@end

@interface AWEMediaDownloadConfigCommon : NSObject
- (BOOL)isForbidDownload;
- (BOOL)needClientWaterMark;
- (BOOL)serverCaptionWatermark;
- (id)watermarkConfig;
- (id)downloadURL;
- (id)p_clientOrNoWatermarkDownloadURL;
- (id)liveDownloadURLFrom:(id)arg;
- (id)p_liveNoWatermarkURLFrom:(id)arg;
@end

@interface AWEMediaDownloadConfigDownload : AWEMediaDownloadConfigCommon
@end

@interface AWEMediaDownloadOptions : NSObject
- (BOOL)allowDownloadWithoutWatermark;
- (AWEAwemeModel *)awemeModel;
@end

@interface AWEShareContext : NSObject
- (AWEAwemeModel *)aweme;
@end

@interface AWEDownloadShareChannel : NSObject
- (AWEMediaDownloadOptions *)downloadOptions;
- (AWEShareContext *)context;
@end

@interface AWEDownloadPhotoAlbumShareChannel : AWEDownloadShareChannel
@end

@interface AWEMediaDownloadWatermarkStage : NSObject
- (BOOL)shouldRun;
@end

@interface AWEMediaDownloadAwemeStage : NSObject
- (BOOL)needAddPhotoAlbumWatermarkByMobile;
@end

@interface TTKPlaybackSpeedManager : NSObject
- (double)maintainedRate;
- (NSArray<NSNumber *> *)speedValues;
@end

@interface TTVideoEngine : NSObject
+ (void)stopOpenGLESActivity;
+ (void)startOpenGLESActivity;
- (double)playbackSpeed;
- (void)setPlaybackSpeed:(double)speed;
- (BOOL)muted;
- (void)setMuted:(BOOL)muted;
- (double)volume;
- (void)setVolume:(double)volume;
- (NSInteger)scaleMode;
- (void)setScaleMode:(NSInteger)mode;
- (BOOL)isEnableBackGroundPlay;
- (void)setIsEnableBackGroundPlay:(BOOL)enable;
- (void)play;
- (void)playVideo;
@end

@interface AWEVideoPlayerController : NSObject
- (float)playbackRate;
- (void)setPlaybackRate:(float)rate;
- (void)setMuted:(BOOL)muted;
- (NSInteger)scalingMode;
- (void)setScalingMode:(NSInteger)mode;
- (void)play;
@end

@interface AWEVideoPlayerView : UIView
- (void)setScalingMode:(NSInteger)mode;
- (void)setPlayer:(id)player scaleMode:(NSInteger)mode rotateType:(NSInteger)rotateType;
@end

@interface TTKMediaVideoPlayerController : NSObject
- (BOOL)isPlaying;
- (BOOL)play;
- (BOOL)pause;
- (void)pauseWithMethod:(NSUInteger)method;
- (BOOL)muted;
- (void)setMuted:(BOOL)muted;
- (double)playbackRate;
- (void)setPlaybackRate:(double)rate;
- (void)changeToSpeed:(double)speed;
- (NSInteger)scalingMode;
- (void)setScalingMode:(NSInteger)mode;
@end

@interface TTKMediaPlayerRuntime : NSObject
- (void)play;
- (void)pause;
- (NSInteger)scalingMode;
- (void)setScalingMode:(NSInteger)mode;
- (NSInteger)scaleMode;
- (void)setScaleMode:(NSInteger)mode;
@end

@interface TTKMediaPlayerEngineComponent : NSObject
- (void)play;
- (void)pause;
- (NSInteger)scaleMode;
- (void)setScaleMode:(NSInteger)mode;
@end

@interface TTKMainPlayer : NSObject
- (BOOL)isPlaying;
- (void)play;
- (void)pause;
- (BOOL)isMuted;
- (void)setMuted:(BOOL)muted;
- (void)setVolume:(double)volume;
- (NSInteger)playerViewScaleMode;
- (void)setPlayerViewScaleMode:(NSInteger)mode;
@end

@interface TTKMainOwnPlayer : NSObject
- (BOOL)isPlaying;
- (void)play;
- (void)pause;
- (void)pause:(BOOL)arg;
- (BOOL)muted;
- (void)setMuted:(BOOL)muted;
- (void)vod_setMuted:(BOOL)muted;
- (void)core_setMuted:(BOOL)muted;
- (double)playbackSpeed;
- (void)setPlaybackSpeed:(double)speed;
- (void)setSpeed:(float)speed;
- (NSInteger)scalingMode;
- (void)setScalingMode:(NSInteger)mode;
@end

@interface IESOwnPlayerWrapper : NSObject
- (void)play;
- (void)pause;
- (void)setMute:(BOOL)muted;
- (NSInteger)scalingMode;
- (void)setScalingMode:(NSInteger)mode;
@end

@interface TTKFeedVideoPlayConfig : NSObject
+ (BOOL)playerStopWhenEnterBackground;
+ (double)playerStopWhenEnterBackgroundDelayTime;
@end

@interface TTKMediaPlayControlService : NSObject
@end

@interface TTKMediaStopFuncComponent : NSObject
@end

@interface TTKMediaPauseFuncComponent : NSObject
@end

@interface TTKAudioPanelService : NSObject
@end

@interface TTAVPlayer2 : NSObject
@end

@interface TTKMediaPlayerViewController_legacy : NSObject
- (NSInteger)scaleMode;
- (void)setScaleMode:(NSInteger)mode;
@end

@interface TTKFeedInteractionPlayerContainerElement : NSObject
- (NSInteger)p_effectivePlayerScalingMode;
- (void)p_syncPlayerScalingModeForCurrentSizeAtSite:(id)site;
- (void)setAppliedPlayerScalingModeValue:(id)value;
- (BOOL)p_shouldReserveSmallDeviceBottomSpaceForViewportSize:(CGSize)size;
- (CGRect)p_playerContainerFrameByApplyingSmallDeviceBottomSpaceToBaseFrame:(CGRect)baseFrame
                                                                   hostView:(UIView *)hostView
                                                                      style:(NSUInteger *)style;
- (CGAffineTransform)p_videoGeometryTransform;
@end

@interface TTKFeedDynamicVideoLayoutHelper : NSObject
@end

@interface TTKFeedPlayControlService : NSObject
@end

@interface TTKFeedDetailPlayControlService : NSObject
@end

@interface TTKFeedPlayerResourceReleaseComponent : NSObject
@end

@interface TTKFeedLiveTabCollectionViewController : UIViewController
@end

@interface TTKFeedLiveTabPlayControlService : NSObject
@end

@interface TTVideoEngineSYSAVPlayer : NSObject
@end

@interface TTKMediaMusicComponent : NSObject
@end

@interface TTKFeedPlayerPlayDefaultInterceptor : NSObject
- (NSInteger)videoContentMode;
- (NSInteger)coverContentMode;
@end

@interface TTKFWTFPlayerScaleInterceptor : NSObject
- (NSInteger)videoContentMode;
- (NSInteger)coverContentMode;
@end

@interface AWEAwemeBaseViewController : UIViewController
- (AWEAwemeModel *)model;
- (void)hideInteractionViews:(BOOL)hide;
- (void)setPureMode:(BOOL)pureMode;
- (void)setPureMode:(BOOL)pureMode animated:(BOOL)animated;
- (void)playerWillLoopPlaying:(id)player;
- (void)willResignActive;
@end

@interface TTKFeedInteractionLongPressSpeedUpManager : NSObject
- (BOOL)isLongPressing;
- (void)startFastPlayBack;
- (void)startFastPlayBack:(BOOL)arg;
- (void)stopFastPlayBack;
- (void)stopFastPlayBack:(BOOL)arg;
- (void)stopFastPlayBack:(BOOL)arg expectedPlaybackRate:(double)rate;
@end

@interface TTKPortraitLongPressSpeedUpPlugin : NSObject
- (void)startLongPressSpeedup;
- (void)endLongPressSpeedup;
@end

@interface TIKTOKFeedSurveyViewController : UIViewController
@end

@interface TTKFeedSurveyViewController : UIViewController
@end

@interface TTKFeedSurveyPopupSheetViewController : UIViewController
@end

@interface TTKPlayInteractionUpvoteManager : NSObject
- (void)onUpvoteButtonClicked;
- (id)upvoteDataController;
@end

@interface TTKLongPressLikeRepostManager : NSObject
- (void)handleLongPressWithGestureRecognizer:(UIGestureRecognizer *)gesture model:(id)model;
@end

@interface AWEShareLinkModel : NSObject
- (NSString *)textForCopy;
- (void)setTextForCopy:(NSString *)text;
@end

@interface AWEFeedCellViewController : AWEAwemeBaseViewController
@end

@interface TTKPlayInteractionAutoScrollManager : NSObject
@end

@protocol KyoTokViewProviding <NSObject>
@optional
- (UIView *)view;
- (UIView *)customView;
@end

@protocol KyoTokDockGlassFactory <NSObject>
+ (UIVisualEffect *)effectWithStyle:(NSInteger)style;
@end

@protocol KyoTokDockGlassConfigurable <NSObject>
@property (nonatomic, getter=isInteractive) BOOL interactive;
@end

@interface TTKTabBar : UIView
- (NSArray<UIView *> *)buttons;
- (UIView *)backgroundView;
- (UIView *)bgView;
- (UIView *)separatorLine;
- (void)updateBackgroundColor:(UIColor *)color;
@end

@interface TTKTabBarController : UIViewController
- (UIView *)tabBar;
- (UIView *)visualTabBar;
- (NSInteger)selectedIndex;
- (NSInteger)selectedButtonType;
- (UIView *)buttonForIndex:(NSInteger)index;
@end

@interface TTKTabBarManager : NSObject
- (id)pendingPageSwitch;
- (void)setPendingPageSwitch:(id)pending;
- (void)p_commitPendingPageSwitch:(id)pending;
@end

@interface AWEFeedContainerViewController : UIViewController
- (UIView *)tabContainerView;
- (UIView *)topTabControlView;
- (UIView *)tabControl;
- (UIView *)searchEntranceView;
- (UIView *)searchEntranceBar;
- (UIView *)MTLiveEntranceView;
- (UIView *)coinStudioEntranceView;
- (UIView *)specialEventEntranceView;
- (UIView *)teenModeEntranceView;
- (UIView *)sharePlayEntranceView;
- (NSArray *)leftFeedTabCornerItems;
- (NSArray *)rightFeedTabCornerItems;
- (NSArray *)feedTabCornerItems;
- (NSArray *)leftTabCornerItems;
- (NSArray *)rightTabCornerItems;
@end

@interface TTKFeedInteractionViewElement : NSObject
- (UIView *)viewIfLoaded;
- (void)setAlpha:(double)alpha animated:(BOOL)animated;
- (void)setElementViewAlpha:(double)alpha withContext:(id)context;
@end

@interface TTKFeedInteractionRightContainerElement : TTKFeedInteractionViewElement
@end

@interface TTKFeedInteractionLeftContainerElement : TTKFeedInteractionViewElement
@end

@interface TTKFeedInteractionBottomActionContainerElement : TTKFeedInteractionViewElement
@end

@interface TTKFeedInteractionTopContainerElement : TTKFeedInteractionViewElement
@end

@interface AWEPlayInteractionBottomElement : TTKFeedInteractionViewElement
@end

@interface AWEPlayInteractionAnchorElement : TTKFeedInteractionViewElement
- (BOOL)shouldShowAnchorView;
- (BOOL)shouldShowAnchorViewWithoutCondition;
@end

@interface TTKECPlayInteractionEcAddProductElement : TTKFeedInteractionViewElement
- (UIView *)addProductButton;
- (void)_showButtonWithAnimation;
@end

@interface TTKPlayInteractionProductTileElement : TTKFeedInteractionViewElement
- (UIView *)productTileView;
- (void)showProductTileWithAnimate:(BOOL)animate;
- (void)addAdFeedProductTileIfNeeded;
- (CGSize)feedProductTileViewSize;
@end

@interface AWEPlayInteractionPromotedTagElement : TTKFeedInteractionViewElement
- (UIView *)promotedLabel;
@end

@interface TTKPlayInteractionAdRecommendTagsElement : TTKFeedInteractionViewElement
- (UIView *)tagView;
@end

@interface AWEPlayInteractionCommercePlayableTagElement : TTKFeedInteractionViewElement
@end

@interface TTKFeedSurveyElement : TTKFeedInteractionViewElement
- (UIView *)surveyContainerView;
@end

@interface TTKFeedSurveyBannerElement : TTKFeedInteractionViewElement
@end

@interface TTKFeedSurveyButtonElement : TTKFeedInteractionViewElement
@end

@interface TTKPlayInteractionUpvoteElement : TTKFeedInteractionViewElement
- (BOOL)isOn;
- (void)buttonClicked;
- (id)upvoteDataController;
@end

@interface AWEFeedVideoButton : UIView
- (UILabel *)label;
- (NSString *)labelString;
- (UIImageView *)aweImageView;
- (UIImageView *)buttonImageView;
- (NSInteger)feedVideoButtonType;
- (void)setImage:(UIImage *)image;
- (void)setImage:(UIImage *)image skipTemplate:(BOOL)skipTemplate;
- (void)setLabelString:(NSString *)labelString;
- (void)setLabelString:(NSString *)labelString fontSize:(double)fontSize maxWidth:(double)maxWidth;
- (void)setLabelStringWithNumber:(NSInteger)number needLocalFormat:(BOOL)needLocalFormat maxWidth:(double)maxWidth;
- (void)p_invalidatePerfLabelCache;
- (double)perfLastMaxWidth;
- (BOOL)perfLastNeedLocal;
- (void)setEnableHDR:(BOOL)enable;
- (void)_onTouchBegin;
- (void)_onTouchUpInside;
@end

@interface TTKFeedInteractionLikeManager : NSObject
- (id)model;
- (void)onLikeButtonClicked;
- (void)onLikeButtonClickedWithEnterMethod:(id)method;
- (void)onVideoPlayerViewDoubleClicked:(CGPoint)point inView:(id)view;
@end

@interface TTKPlayInteractionLikeElement : TTKFeedInteractionViewElement
- (void)enableFeedButtonHDR:(BOOL)enable;
- (AWEFeedVideoButton *)i18nTitleButton;
@end

@interface AWEPlayInteractionCommentElement : TTKFeedInteractionViewElement
- (AWEFeedVideoButton *)commentButton;
@end

@interface TTKPlayInteractionFavoriteElement : TTKFeedInteractionViewElement
- (AWEFeedVideoButton *)favoriteButton;
- (void)playFavoriteAnimation;
- (void)playUnfavoriteAnimation;
- (void)playNativeFavoriteAnimation:(BOOL)favorited;
- (void)setIconToFavorite;
- (void)setIconToUnfavorite;
- (void)buttonClicked;
@end

@interface TTKFavoriteAnimationNativeView : UIView
- (void)updateImagesForFavorited:(BOOL)favorited;
- (void)playFavoriteAnimationWithCompletion:(void (^)(void))completion;
- (void)playUnfavoriteAnimationWithCompletion:(void (^)(void))completion;
@end

@protocol TTKLikeAnimationHelperDelegate <NSObject>
@optional
- (void)likeAnimationHelperWillPlayLikeAnimation:(id)helper;
- (void)likeAnimationHelperWillPlayDisLikeAnimation:(id)helper;
- (void)likeAnimationHelperDidPlayLikeAnimation:(id)helper;
- (void)likeAnimationHelperDidPlayDisLikeAnimation:(id)helper;
@end

@interface TTKLikeAnimationNativeView : UIView
- (void)updateLikeImageView:(BOOL)liked;
- (void)playLikeAnimationWithCompletion:(void (^)(void))completion;
- (void)playUnLikeAnimationWithCompletion:(void (^)(void))completion;
@end

@interface TTKLikeAnimationHelper : NSObject
@property (nonatomic, weak) id<TTKLikeAnimationHelperDelegate> delegate;
- (UIView *)targetView;
- (UIView *)iconView;
- (void)playLikeAnimationWithIconView:(UIView *)iconView;
- (void)playDislikeAnimationWithIconView:(UIView *)iconView;
- (void)playLikeAnimation;
- (void)playDislikeAnimation;
- (void)playWiggleAnimationWithIconView:(UIView *)iconView;
@end

@interface AWEPlayInteractionShareElement : TTKFeedInteractionViewElement
- (AWEFeedVideoButton *)shareButton;
@end

@interface AWEPlayInteractionMusicView : UIView
- (UIView *)musicButton;
@end

@interface AWEPlayInteractionMusicElement : TTKFeedInteractionViewElement
- (AWEPlayInteractionMusicView *)musicView;
- (void)kyotok_exportMedia:(UILongPressGestureRecognizer *)gesture;
@end

@interface AWENewVersionAlertManager : NSObject
@end

@interface AWENewVersionCheckInfo : NSObject
- (NSNumber *)forceUpdate;
@end

@interface AWERouter : NSObject
@end

@interface AWEInternationalFormatter : NSObject
@end

@interface AWEExtensionInternationalFormatter : NSObject
@end

@interface ACCInternationalFormatter : NSObject
@end

@interface BDLocalization : NSObject
@end

@interface TUXLocaleFormatUtils : NSObject
@end

@interface TTKCommentCountFormatter : NSObject
@end

@interface TTKInboxCountFormatter : NSObject
@end

@interface TIKTOKProfileSocialStatisticView : UIView
@end

@interface TIKTOKSocialStatisticViewController : UIViewController
@end

@interface TUXNumberFormatter : NSObject
@end

@interface TUXPartialCapabilityProvider : NSObject
@end

@interface TTKSearchNumberFormatter : NSObject
@end

@interface AWEDateTimeFormatter : NSObject
@end

@interface AWEExtensionDateFormatter : NSObject
@end

@interface TIMPBAutoFallbackRequest : NSObject
@end

@interface TIMOConversation : NSObject
+ (instancetype)instanceWithSDKInstance:(id)sdk conversationIdentifier:(NSString *)cid;
- (NSString *)identifier;
- (void)setIdentifier:(NSString *)identifier;
- (NSString *)name;
- (BOOL)isCurrentUserAParticipant;
- (BOOL)isGroupChat;
- (NSUInteger)unreadCount;
- (void)markAllMessagesAsReadWithMode:(NSUInteger)mode completion:(void (^)(NSError *))completion;
- (void)applyAttributesFromModel:(id)model
                        coreInfo:(id)coreInfo
                        settings:(id)settings
          skipLastMessageRefresh:(BOOL)skipLast
          skipUnreadIndexRefresh:(BOOL)skipUnread
       useCachedConversationInfo:(BOOL)useCached;
@end

@interface AWEIMChatModel : NSObject
- (NSString *)ci_sessionId;
- (NSString *)sessionId;
- (NSString *)name;
- (id)conversation;
- (id)previewConversation;
@end

@interface AWEIMInboxDataManager : NSObject
+ (instancetype)sharedInstance;
- (NSArray *)getAllChatModels;
- (NSArray *)getShareableChatModels;
- (NSArray *)getRecentChatModelsWithLimitCount:(NSInteger)limit;
@end

@interface KyoTokStickerStorage : NSObject
+ (id)sharedStorage;
+ (id)im_getRecentSentStickers;
+ (id)im_getFavStickerList;
+ (id)im_getFavoriteList;
+ (id)im_getFavoriteGiphyStickers;
+ (id)im_getSuggestedStickersList;
@end

@interface KyoTokRecentSentStickerProvider : NSObject
- (id)getRecentStickerList;
- (void)getRecentStickerListWithRefreshIfNeeded:(void (^)(id list))completion;
@end

@interface AWEIMStickerModel : NSObject
- (NSNumber *)identifier;
- (NSString *)displayName;
- (id)staticURLModel;
- (id)animateURLModel;
@end

@interface AWEStreakBusinessModel : NSObject
- (BOOL)isEmptyModel;
- (BOOL)isFake;
@end

@interface AWEStreakService : NSObject
+ (AWEStreakBusinessModel *)getStreakModelWithConversationID:(NSString *)cid scene:(NSInteger)scene;
+ (AWEStreakBusinessModel *)getServerStreakModelWithConversationID:(NSString *)cid scene:(NSInteger)scene;
@end

@interface KyoTokStreakCalcInfo : NSObject
- (instancetype)initWithStreakValue:(id)streakValue;
- (long long)activeStart;
- (long long)activeBefore;
- (long long)remindAt;
- (long long)endAt;
@end

@interface KyoTokStreakCalcTool : NSObject
+ (NSInteger)getStreakStatusWithInfo:(id)info anchorTime:(long long)anchorTime;
@end

@interface KyoTokStreakStatusUtils : NSObject
+ (BOOL)isOngoing:(NSInteger)status;
+ (BOOL)isEnded:(NSInteger)status;
@end

@interface KyoTokInboxCellStreakInfoService : NSObject
- (void)updateWithModel:(id)model;
@end

@interface AWEURLModel : NSObject
- (long long)remoteFileSize;
- (double)imageWidth;
- (double)imageHeight;
- (NSArray<NSString *> *)originURLList;
- (NSArray<NSString *> *)URLList;
@end

@interface KyoTokIMStickerBase : NSObject
- (long long)stickerID;
- (NSString *)title;
- (AWEURLModel *)thumbnail;
- (AWEURLModel *)image;
@end

@interface KyoTokIMStickerItem : NSObject
- (instancetype)initWithDictionary:(NSDictionary *)dict error:(NSError **)error;
- (id)stickerID;
- (NSString *)name;
- (AWEURLModel *)urlModel;
- (KyoTokIMStickerBase *)base;
@end

@interface KyoTokIMStickerFavoriteDataManager : NSObject
- (id)dataSource;
- (void)setDataSource:(id)dataSource;
- (void)preloadFavoriteList;
@end

@interface KyoTokAWEIMRecentSentStickerDataManager : NSObject
+ (instancetype)sharedInstance;
@end

@interface AWEIMTextMessageContent : NSObject
- (instancetype)initWithText:(NSString *)text;
@end

@interface AWEIMSendMessageModel : NSObject
@end

@interface AWEIMSendTextMessageModel : AWEIMSendMessageModel
- (instancetype)initWithContent:(AWEIMTextMessageContent *)content;
@end

@interface KyoTokAWEIMStickerMessageModelCreater : NSObject
+ (id)createStickerMessageWith:(id)sticker
                 messageSource:(NSInteger)source
                     fromScene:(NSUInteger)scene
              usernameForNudge:(NSString *)username;
@end

@interface AWEIMSendMessageController : NSObject
+ (instancetype)sharedInstance;
- (id)sendMessage:(id)sendModel conversation:(id)conversation;
@end

@interface AWEIMLightInteractionConfigModel : NSObject
- (NSString *)interactionName;
- (void)setInteractionName:(NSString *)interactionName;
@end

@interface AWEIMChatListCellLightInteractionService : NSObject
+ (AWEIMLightInteractionConfigModel *)getLightInteractionConfigWithChatModel:(id)chatModel;
@end

@interface AWEIMLightInteractionSendContext : NSObject
- (void)setInteractionName:(NSString *)interactionName;
- (void)setConversationId:(NSString *)conversationId;
- (void)setIsGroupChat:(BOOL)isGroupChat;
- (void)setNeedPermisson:(BOOL)needPermission;
- (void)setNeedVibration:(BOOL)needVibration;
- (void)setEntranceShowToast:(BOOL)showToast;
- (void)setEnterFrom:(NSString *)enterFrom;
@end

@interface AWEIMLightInteractionEntranceViewModel : NSObject
- (instancetype)initWithEntranceConfig:(AWEIMLightInteractionConfigModel *)config;
- (id)resourceModel;
- (void)sendLightInteractionMessageWithContext:(AWEIMLightInteractionSendContext *)context
                                withCompletion:(id)completion;
@end

@interface KyoTokIMMessageListVC : UIViewController
- (id)conversation;
- (id)messageConversation;
@end

@interface AWECreateAwemeResponse : NSObject
- (AWEAwemeModel *)aweme;
@end

@interface AWEPublishFinishedStage : NSObject
- (AWECreateAwemeResponse *)createAwemeResponse;
- (void)executeTask;
@end

@interface AWEPublishFinalStage : NSObject
- (AWECreateAwemeResponse *)createAwemeResponse;
- (void)executeTask;
@end

@interface AWEPublishBaseTask : NSObject
- (AWEAwemeModel *)aweme;
@end

@interface AWEPublishService : NSObject
- (void)task:(id)task didEndWithResult:(NSInteger)result error:(NSError *)error;
- (void)task:(id)task didWholeEndWithResult:(NSInteger)result error:(NSError *)error;
@end

@interface TTKUpvoteDataControllerPublishModel : NSObject
- (BOOL)isAddText;
- (id)upvote;
- (void)setUpvote:(id)upvote;
- (AWEAwemeModel *)awemeModel;
- (void)setAwemeModel:(AWEAwemeModel *)aweme;
- (BOOL)notShowToast;
- (void)setNotShowToast:(BOOL)notShow;
- (NSUInteger)upvoteType;
- (void)setUpvoteType:(NSUInteger)type;
- (void (^)(NSError *error))completion;
- (void)setCompletion:(void (^)(NSError *error))completion;
@end

@interface TTKUpvoteDataController : NSObject
- (NSString *)awemeId;
+ (instancetype)findCacheDataControllerWithAwemeId:(NSString *)awemeID;
+ (instancetype)dataControllerWithAwemeId:(NSString *)awemeID;
- (BOOL)haveMyUpvote;
- (BOOL)haveMyVideoRepost;
- (id)createMyUpvote;
- (void)publishUpvoteWithModel:(TTKUpvoteDataControllerPublishModel *)model;
@end

@interface AWEUserPostsDataManager : NSObject
- (BOOL)isCurrentUser;
- (NSArray *)dataSource;
- (NSArray *)normalDataSource;
- (NSArray *)originDataSource;
- (void)setDataSource:(id)dataSource;
- (void)setNormalDataSource:(id)dataSource;
- (void)dataSourceAddNewPosts:(id)posts;
- (void)addNewPosts:(id)posts toDataSource:(id)dataSource;
- (void)p_postworkSortingWithRsp:(id)rsp;
- (void)p_loadCachedPostWorksIfNeed;
- (void)flowChunkRequestDidReceiveDictionary:(id)dict cost:(double)cost;
@end

@interface TTKProfileHomeViewController : UIViewController
- (void)publishSession:(id)session didFinishCreateAweme:(id)aweme;
- (void)didPostAweme:(id)notification;
@end

@interface AWEAwemeManager : NSObject
+ (void)interactAwemeItem:(AWEAwemeModel *)aweme
         originItemWithID:(NSString *)originItemID
                   action:(NSInteger)action
              adExtraData:(NSDictionary *)adExtraData
              referString:(NSString *)referString
               completion:(void (^)(id response, NSError *error))completion;
@end

@interface TTKRepostPublisher : NSObject
+ (instancetype)shared;
- (id)publishModelWithAwemeModel:(AWEAwemeModel *)aweme;
- (void)publishWithModel:(id)publishModel;
@end

@interface TIMOConversationsDataSource : NSObject
- (NSArray *)currentConversations;
@end

@interface TIMOMessage : NSObject
- (id)serverMessageID;
- (long long)sender;
- (id)content;
- (BOOL)recalled;
- (id)recallUID;
@end

@interface TIMCommandActorRecallMessage : NSObject
@end

@interface AWEIMMessage : NSObject
- (double)createTimeInterval;
- (NSInteger)createTime;
- (long long)serverMessageID;
- (BOOL)sendFromMe;
- (BOOL)recalled;
- (id)recallUID;
@end

@interface AWEIMTextMessage : AWEIMMessage
- (NSString *)text;
@end

@interface AWEIMMessageBaseCellViewModel : NSObject
- (AWEIMMessage *)message;
- (AWEIMMessage *)getUnderlyingMessage;
@end

@interface AWEIMTextMessageCellViewModel : AWEIMMessageBaseCellViewModel
- (NSString *)displayTextContent;
@end

@interface AWEIMUserMessageCellView : UIView
- (AWEIMMessage *)message;
- (AWEIMMessageBaseCellViewModel *)cellViewModel;
- (AWEIMMessageBaseCellViewModel *)userCellViewModel;
- (UIView *)displayBubbleView;
- (UIView *)mainBubbleView;
@end

@interface AWEPlayInteractionUserAvatarElementViewModel : NSObject
- (NSUInteger)followStatus;
- (void)onFollowViewClicked:(id)sender;
@end

@interface AWEPlayInteractionUserAvatarElement : TTKFeedInteractionViewElement
- (AWEPlayInteractionUserAvatarElementViewModel *)viewModel;
- (NSString *)authorDisplayName;
- (BOOL)canFollowAuthor;
- (void)onFollowViewClicked:(id)sender;
@end

@interface IESMMCameraConfig : NSObject
- (NSUInteger)preferedFrameRate;
- (void)setPreferedFrameRate:(NSUInteger)fps;
- (NSUInteger)preferedMinFrameRate;
- (void)setPreferedMinFrameRate:(NSUInteger)fps;
- (NSUInteger)cameraDropFps;
- (void)setCameraDropFps:(NSUInteger)fps;
- (BOOL)enablePhotoCaptureFormat;
- (void)setEnablePhotoCaptureFormat:(BOOL)enable;
- (BOOL)enableDarkLightOptimize;
- (void)setEnableDarkLightOptimize:(BOOL)enable;
- (BOOL)enableVEAdaptivePerf;
- (void)setEnableVEAdaptivePerf:(BOOL)enable;
- (BOOL)disableSquareCapture;
- (void)setDisableSquareCapture:(BOOL)disable;
@end

@interface IESMMCaptureKitConfig : NSObject
- (NSUInteger)maxFrameRate;
- (void)setMaxFrameRate:(NSUInteger)fps;
- (NSUInteger)minFrameRate;
- (void)setMinFrameRate:(NSUInteger)fps;
- (NSInteger)cameraOutputHighFrameRate;
- (void)setCameraOutputHighFrameRate:(NSInteger)fps;
- (BOOL)enablePhotoCaptureFormat;
- (void)setEnablePhotoCaptureFormat:(BOOL)enable;
- (BOOL)enableDarkLightOptimize;
- (void)setEnableDarkLightOptimize:(BOOL)enable;
- (BOOL)disableSquareCapture;
- (void)setDisableSquareCapture:(BOOL)disable;
@end

@interface IESMMParamModule : NSObject
@end

@interface VEAdaptivePerfManager : NSObject
@end

@interface VEMovieWriterUnit : NSObject
@end

@interface VEVTMovieWriterUnit : NSObject
@end

@interface VEMovieWriterWrapper : NSObject
@end

@interface IESMMStoryConfig : NSObject
@end

@interface ACCMainShootAdaptivePreviewPolicyHub : NSObject
@end

@interface ACCMainShootCameraConfigVEAdaptivePolicy : NSObject
@end

@interface IESMMARCamera : NSObject
@end

@interface VERecorderSession : NSObject
- (void)enableHighFramerate:(NSInteger)fps;
@end

@interface VEAdaptiveFrameRateController : NSObject
@end

@interface VERecorderSplitUnit : NSObject
@end

@interface VEMoviePlayer : NSObject
@end

@interface VEPlayerUnit : NSObject
@end

@interface IESMediaInfo : NSObject
@end

@interface VEEditorSessionConfig : NSObject
@end

@interface ACCNLEEditPreviewWrapper : NSObject
@end

@interface IESMMCaptureKit : NSObject
- (BOOL)p_configureCameraFormatForHighFpsWithMaxFps:(NSInteger)maxFps minFps:(NSInteger)minFps;
- (void)chooseBestFormatWithMaxFps:(NSInteger)maxFps minFps:(NSInteger)minFps;
- (void)setFrameRate:(NSUInteger)fps;
- (void)setFrameRateWithMinimum:(NSUInteger)minFps maximum:(NSUInteger)maxFps;
- (void)setSessionPreset:(id)preset;
@end

@interface VEVideoConfig : NSObject
- (NSInteger)targetFPS;
- (void)setTargetFPS:(NSInteger)fps;
@end

@interface ACCABTestTiktok : NSObject
- (NSInteger)shootCameraRefinePreferredFPS:(BOOL)arg1 isBackCamera:(BOOL)isBack enableHighFps:(BOOL)enableHigh;
@end

@interface ACCCameraControlWrapper : NSObject
- (void)resetPreferredFrameRate:(NSUInteger)fps;
@end

@interface ACCMainShootPolicyRecorderRoute : NSObject
+ (void)resetPreferredFrameRate:(NSUInteger)fps recorder:(id)recorder publishModel:(id)model;
+ (void)resetPreferredFrameRate:(NSUInteger)fps cameraControl:(id)control publishModel:(id)model;
@end

@interface ACCMainShootAdaptivePerfEngine : NSObject
- (NSInteger)maxSupportedFPS;
- (void)setMaxSupportedFPS:(NSInteger)fps;
- (NSInteger)minSupportedFPS;
- (void)setMinSupportedFPS:(NSInteger)fps;
- (NSInteger)p_calculateUpdatedCameraFPS:(NSInteger)fps avgProcessFrameTime:(double)time FpsChangeMode:(NSInteger)mode;
@end

@interface ACCMainShootPolicySnapshot : NSObject
- (NSInteger)targetCaptureFPS;
@end

@interface ACCCameraSourceWriter : NSObject
- (void)setWriteFps:(NSInteger)fps;
@end

@interface AWEVideoRecordOutputParameter : NSObject
+ (NSUInteger)editVideoDefaultFrameRate;
+ (NSUInteger)editVideoMaximumFrameRate;
- (NSUInteger)editVideoDefaultFrameRate;
- (NSUInteger)editVideoMaximumFrameRate;
- (void)setEditVideoDefaultFrameRate:(NSUInteger)fps;
- (void)setEditVideoMaximumFrameRate:(NSUInteger)fps;
@end

@interface AWEUserWorkCollectionViewCell : UICollectionViewCell
- (UIImageView *)imageView;
@end

@interface AWEDetailAwemeCollectionViewCell : UICollectionViewCell
- (UIImageView *)imageView;
- (UIImageView *)coverImageView;
@end

@interface BDImageView : UIImageView
@end

@interface TTKStoryAvatarView : UIView
- (UIView *)contentView;
- (UIView *)border;
- (UIView *)innerBorder;
@end

@interface TTKAvatarRingView : UIView
@end

@interface TTKCommentAvatarView : UIView
- (CALayer *)borderLayer;
@end

@interface AWEIMAvatarView : UIView
- (UIView *)imageView;
@end

@interface TTKAvatarSocialAvatarView : UIView
- (UIView *)avatarView;
@end

@interface AWEPlayInteractionUserAvatarView : UIView
- (UIView *)userAvatarView;
@end

@interface TTKProfileAvatarNormalComponent : NSObject
- (UIView *)avatar;
- (UIView *)getCurrentAvatar;
@end

@interface TTKTabBarButton : UIButton
- (UIViewController *)viewController;
- (NSInteger)type;
@end

@interface TTKTabBarButtonDefaultContentView : UIView
@end

@interface TTKTransitionTabBarSnapshotHelper : NSObject
@end

@interface TTKTabBarLiquidGlassConfig : NSObject
@end

@interface AWEABTestManager : NSObject
+ (instancetype)sharedManager;
+ (instancetype)sharedInstance;
- (NSDictionary *)stableValues;
@end

@interface BDABTestManager : NSObject
+ (instancetype)sharedManager;
+ (instancetype)sharedInstance;
+ (id)getExperimentValueForKey:(id)key withExposure:(BOOL)exposure;
- (NSDictionary *)experiments;
@end

@interface TTKIOS26LiquidGlassSwitch : NSObject
@end

@interface TTKPhotoModeABTest : NSObject
@end

@interface TTKVisualSearchAppearanceConfig : NSObject
@end

@interface AWEFeedInteractionElementScreenAdaptor : NSObject
@end

@interface TTKBizUIComponentDependencyImpl : NSObject
@end

@interface TTKPhotoModeNeutralBackdropCoordinator : NSObject
@end

@interface TUXAppInfoUtils : NSObject
@end

@interface TUXExperiments : NSObject
@end

@interface TTKFeedTabConfig : NSObject
@end

@interface TTKFeedTopTabUIConfig : NSObject
@end

@interface TTKInboxConfig : NSObject
@end

@interface TTKAutoPickABConfig : NSObject
@end

@interface TTKClientABTest : NSObject
@end

@interface TTKStoryNetworkService : NSObject
@end

@interface TTKStoryManager : NSObject
@end

@interface AWEIMBaseSingleConversationFeatureConfig : NSObject
@end

@interface AWEIMBaseGroupConversationFeatureConfig : NSObject
@end

@interface AWEIMPublicGroupConversationFeatureConfig : NSObject
@end

@interface AWEIMStrangerConversationFeatureConfig : NSObject
@end

@interface KyoTokYYTextLayoutLike : NSObject
- (NSAttributedString *)text;
@end

@interface AWEPlayInteractionDescriptionLabel : UIView
- (NSString *)text;
- (NSAttributedString *)attributedText;
- (id)textLayout;
@end

@interface AWECommentModel : NSObject
- (NSString *)content;
@end

@interface TTKCommentCellInteractorDelegator : NSObject
@end

@interface TTKStoreRegionService : NSObject
@end

@interface TTKStoreRegionModel : NSObject
@end

@interface TTKStoreRegionManager : NSObject
@end

@interface TIKTOKRegionManager : NSObject
@end

@interface IESOverseasFeatureRegionUtils : NSObject
@end

@interface GBLRegionServiceImpl : NSObject
@end

@interface KyoTokChangeRegionUtils : NSObject
@end

@interface BDInstallGlobalConfig : NSObject
@end

@interface TTInstallIDManager : NSObject
@end

@interface TTNetworkManager : NSObject
@end

@interface TTNetworkManagerChromium : NSObject
@end

@interface AWENetworkRequestSerializer : NSObject
@end

@interface AWENetworkServiceRequestJSONSerializer : NSObject
@end

@interface TTInstallGetHTTPRequestSerializer : NSObject
@end

@interface TTTInstallIDPostDataHttpRequestSerializer : NSObject
@end

@interface TTLHAppBaseInfo : NSObject
@end

@interface AWESecurity : NSObject
@end

@interface CTCarrier : NSObject
@end


#pragma mark - Shared state & weak registries

FOUNDATION_EXTERN const CGFloat KyoTokOLEDBarAlpha;
FOUNDATION_EXTERN const CGFloat KyoTokOLEDHUDAlpha;
FOUNDATION_EXTERN BOOL KyoTokSettingOLEDAlpha;
FOUNDATION_EXTERN BOOL KyoTokBypassRepostConfirm;

FOUNDATION_EXTERN void KyoTokWeakAdd(NSHashTable *table, id obj);
FOUNDATION_EXTERN NSArray *KyoTokWeakAll(NSHashTable *table);

FOUNDATION_EXTERN NSHashTable<AWEAwemeBaseViewController *> *KyoTokActiveFeedControllers(void);
FOUNDATION_EXTERN NSHashTable<TTKTabBar *> *KyoTokActiveTabBars(void);
FOUNDATION_EXTERN NSHashTable<TTKTabBarController *> *KyoTokActiveTabBarControllers(void);
FOUNDATION_EXTERN NSHashTable<AWEFeedContainerViewController *> *KyoTokActiveFeedContainers(void);
FOUNDATION_EXTERN NSHashTable<TTKFeedInteractionViewElement *> *KyoTokActiveHUDElements(void);
FOUNDATION_EXTERN NSMapTable<id, id> *KyoTokElementModelMap(void);
FOUNDATION_EXTERN NSMapTable<AWEFeedVideoButton *, NSNumber *> *KyoTokVideoButtonNumbers(void);
FOUNDATION_EXTERN NSHashTable<AWENewFeedTableViewController *> *KyoTokActiveFeedTables(void);
FOUNDATION_EXTERN NSHashTable<AWEHotListDataController *> *KyoTokActiveDataControllers(void);
FOUNDATION_EXTERN NSHashTable<id> *KyoTokActiveSecondaryFeedControllers(void);
FOUNDATION_EXTERN NSHashTable<TTVideoEngine *> *KyoTokActiveVideoEngines(void);
FOUNDATION_EXTERN NSHashTable<TTKMediaVideoPlayerController *> *KyoTokActiveMediaControllers(void);
FOUNDATION_EXTERN NSHashTable<TTKMediaPlayerRuntime *> *KyoTokActivePlayerRuntimes(void);
FOUNDATION_EXTERN NSHashTable<TTKMediaPlayerEngineComponent *> *KyoTokActiveEngineComponents(void);
FOUNDATION_EXTERN NSHashTable<TTKMainPlayer *> *KyoTokActiveMainPlayers(void);
FOUNDATION_EXTERN NSHashTable<TTKMainOwnPlayer *> *KyoTokActiveMainOwnPlayers(void);
FOUNDATION_EXTERN NSHashTable<IESOwnPlayerWrapper *> *KyoTokActiveOwnWrappers(void);
FOUNDATION_EXTERN NSHashTable<TTKFeedInteractionPlayerContainerElement *> *KyoTokActivePlayerContainers(void);
FOUNDATION_EXTERN NSHashTable<TIMOConversationsDataSource *> *KyoTokActiveConversationSources(void);
FOUNDATION_EXTERN NSHashTable<TIMOConversation *> *KyoTokActiveConversations(void);
FOUNDATION_EXTERN NSHashTable<AWEIMUserMessageCellView *> *KyoTokActiveChatCells(void);
FOUNDATION_EXTERN NSHashTable<UICollectionViewCell *> *KyoTokActiveCoverCells(void);

#pragma mark - Shared utilities & live setting updates

FOUNDATION_EXTERN UIViewController *KyoTokTopHostViewController(void);
FOUNDATION_EXTERN AWENewFeedTableViewController *KyoTokCurrentFeedTableController(void);
FOUNDATION_EXTERN NSString *KyoTokFormatExactNumber(NSInteger number);
FOUNDATION_EXTERN NSString *KyoTokFormatExactTimestamp(double timestamp);
FOUNDATION_EXTERN BOOL KyoTokLooksLikeAbbreviatedCount(NSString *text);
FOUNDATION_EXTERN void KyoTokTriggerSwipeHapticIfEnabled(void);
FOUNDATION_EXTERN void KyoTokTriggerTabHapticIfEnabled(void);
FOUNDATION_EXTERN void KyoTokApplyLiveVisualSettings(void);
FOUNDATION_EXTERN void KyoTokPerformFeedRefresh(BOOL fullNetworkRefresh, NSString *toastText);
FOUNDATION_EXTERN void KyoTokScheduleFeedRefresh(BOOL fullNetworkRefresh, NSString *toastText);
FOUNDATION_EXTERN void KyoTokHandleSettingChanged(NSString *changed);

#pragma mark - Cross-domain hook helpers

FOUNDATION_EXTERN id KyoTokFilterFeedArray(id array);
FOUNDATION_EXTERN BOOL KyoTokHasDimmedAncestor(UIView *view);
FOUNDATION_EXTERN void KyoTokApplyOLEDToTabBarController(TTKTabBarController *tabVC, BOOL oledDim);
FOUNDATION_EXTERN void KyoTokApplyOLEDToContainer(AWEFeedContainerViewController *container, BOOL oledDim);
FOUNDATION_EXTERN void KyoTokApplyOLEDToAllHUDElements(BOOL oledDim);
FOUNDATION_EXTERN void KyoTokRefreshActiveVideoButtons(void);

FOUNDATION_EXTERN void KyoTokApplyTabBarGlassToAll(BOOL animated);
FOUNDATION_EXTERN void KyoTokSyncTabBarSelection(TTKTabBarController *controller, BOOL animated);
FOUNDATION_EXTERN void KyoTokSyncTabBarSelectionCommitted(TTKTabBarController *controller, BOOL selectionChanged, BOOL animated);
FOUNDATION_EXTERN void KyoTokSyncTabBarSelectionForTab(TTKTabBarController *controller, id selectedTab, BOOL animated);

FOUNDATION_EXTERN void KyoTokEnsureBackgroundAudioSession(void);
FOUNDATION_EXTERN void KyoTokHandleAppWillResignActive(void);
FOUNDATION_EXTERN void KyoTokHandleAppDidEnterBackground(void);
FOUNDATION_EXTERN void KyoTokHandleAppWillEnterForeground(void);
FOUNDATION_EXTERN void KyoTokApplyLiveVideoEngineSettings(void);
FOUNDATION_EXTERN void KyoTokApplyLivePlaybackRate(void);
FOUNDATION_EXTERN BOOL KyoTokIsLaunchMuteActive(void);
FOUNDATION_EXTERN void KyoTokDisarmLaunchMute(BOOL showToast);
FOUNDATION_EXTERN void KyoTokCancelHoldSpeed(void);
FOUNDATION_EXTERN void KyoTokInstallHoldSpeedGestureOnFeedVC(AWEAwemeBaseViewController *vc);

FOUNDATION_EXTERN void KyoTokApplyRoundedCoverToCell(UICollectionViewCell *cell, BOOL rounded);
FOUNDATION_EXTERN void KyoTokApplyLiveAvatarShapes(void);

FOUNDATION_EXTERN void KyoTokUpdateChatTimestampForCell(AWEIMUserMessageCellView *cell);
FOUNDATION_EXTERN void KyoTokScheduleAutoStreakCheck(void);
FOUNDATION_EXTERN void KyoTokApplyLiveNickGradients(void);
FOUNDATION_EXTERN void KyoTokApplyLiveVisualStreaks(void);

#pragma mark - Domain hook initializers

FOUNDATION_EXTERN void KyoTokInitFeedHooks(void);
FOUNDATION_EXTERN void KyoTokInitTabBarHooks(void);
FOUNDATION_EXTERN void KyoTokInitPlayerHooks(void);
FOUNDATION_EXTERN void KyoTokInitSocialHooks(void);
FOUNDATION_EXTERN void KyoTokInitAntiRevokeHooks(void);
FOUNDATION_EXTERN void KyoTokInitLinkCleanerHooks(void);
FOUNDATION_EXTERN void KyoTokClearAntiRevokeCache(void);
FOUNDATION_EXTERN void KyoTokRefreshAntiRevokeBadges(void);
FOUNDATION_EXTERN void KyoTokPresentSavedDMs(UIViewController *presenter);
FOUNDATION_EXTERN void KyoTokInitCommentHooks(void);
FOUNDATION_EXTERN void KyoTokInitCameraHooks(void);
FOUNDATION_EXTERN void KyoTokInitVisualHooks(void);
FOUNDATION_EXTERN void KyoTokInitSystemHooks(void);
FOUNDATION_EXTERN void KyoTokInitNickGradientHooks(void);
FOUNDATION_EXTERN void KyoTokInitStreakVisualHooks(void);
