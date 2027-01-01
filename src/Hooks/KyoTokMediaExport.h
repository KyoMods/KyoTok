#import <UIKit/UIKit.h>

@class AWEDownloadShareChannel;
typedef void (^KyoTokDownloadShareCompletion)(NSUInteger result, NSError *error);

FOUNDATION_EXTERN BOOL KyoTokInterceptDownloadShare(AWEDownloadShareChannel *channel, KyoTokDownloadShareCompletion completion);
