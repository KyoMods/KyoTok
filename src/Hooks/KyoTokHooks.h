#import <Foundation/Foundation.h>

FOUNDATION_EXTERN void KyoTokInitFeatureHooks(void);
FOUNDATION_EXTERN void KyoTokMarkAllChatsAsRead(void);
FOUNDATION_EXTERN void KyoTokRenewStreaksNow(BOOL manual);
FOUNDATION_EXTERN void KyoTokLoadUserStickers(void (^completion)(NSArray<NSDictionary *> *items));
FOUNDATION_EXTERN void KyoTokProcessOwnVideosNow(BOOL manual);
