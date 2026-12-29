#import <Foundation/Foundation.h>

// Returns Russian when the active KyoTok language is @"ru", otherwise English (default).
FOUNDATION_EXTERN NSString *KyoTokL(NSString *ru, NSString *en);

// Translates a Russian key string from KyoTokSettings into English when language is @"en".
FOUNDATION_EXTERN NSString *KyoTokTr(NSString *ru);
