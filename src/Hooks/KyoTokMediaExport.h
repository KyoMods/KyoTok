#import <UIKit/UIKit.h>

@class AWEDownloadShareChannel;
@class AWEMusicModel;
typedef void (^KyoTokDownloadShareCompletion)(NSUInteger result, NSError *error);

FOUNDATION_EXTERN BOOL KyoTokInterceptDownloadShare(AWEDownloadShareChannel *channel, KyoTokDownloadShareCompletion completion);
FOUNDATION_EXTERN void KyoTokPresentMusicDownload(AWEMusicModel *music);
