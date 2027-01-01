#import <Foundation/Foundation.h>

// Normalize the languages KyoTok ships and detect the host's UI language.
FOUNDATION_EXTERN NSString *KyoTokSupportedLanguageCode(NSString *identifier);
FOUNDATION_EXTERN NSString *KyoTokDetectedLanguageCode(void);

// Returns Russian or English according to the active KyoTok language.
FOUNDATION_EXTERN NSString *KyoTokL(NSString *ru, NSString *en);

// Translates a Russian key string from KyoTokSettings into English when language is @"en".
FOUNDATION_EXTERN NSString *KyoTokTr(NSString *ru);
