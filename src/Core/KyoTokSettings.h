#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import "KyoTokL10n.h"

extern NSNotificationName const KyoTokSettingsDidChangeNotification;
extern NSString * const KyoTokChangedSettingKey;
extern NSNotificationName const KyoTokPetEventNotification;
extern NSString * const KyoTokPetEventKey;
extern const NSUInteger KyoTokMaxQuickSettings;
extern const NSUInteger KyoTokSettingsBackupMaxBytes;

@interface KyoTokSectionInfo : NSObject
@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) NSString *subtitle;
@property (nonatomic, copy, readonly) NSString *symbol;
+ (instancetype)sectionWithID:(NSString *)identifier
                        title:(NSString *)title
                     subtitle:(NSString *)subtitle
                       symbol:(NSString *)symbol;
@end

@interface KyoTokSettingItem : NSObject
@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *sectionID;
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) NSString *subtitle;
@property (nonatomic, copy, readonly) NSString *symbol;
@property (nonatomic, assign, readonly) BOOL defaultValue;
+ (instancetype)itemWithID:(NSString *)identifier
                 sectionID:(NSString *)sectionID
                     title:(NSString *)title
                  subtitle:(NSString *)subtitle
                    symbol:(NSString *)symbol
              defaultValue:(BOOL)defaultValue;
@end

@interface KyoTokRegionOption : NSObject
@property (nonatomic, copy, readonly) NSString *code;        // Empty string for system default
@property (nonatomic, copy, readonly) NSString *flag;
@property (nonatomic, copy, readonly) NSString *name;
@property (nonatomic, copy, readonly) NSString *mcc;
@property (nonatomic, copy, readonly) NSString *mnc;
@property (nonatomic, copy, readonly) NSString *carrierName;
+ (instancetype)regionWithCode:(NSString *)code
                          flag:(NSString *)flag
                          name:(NSString *)name
                           mcc:(NSString *)mcc
                           mnc:(NSString *)mnc
                   carrierName:(NSString *)carrierName;
@end

@interface KyoTokAccentOption : NSObject
@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *name;
@property (nonatomic, assign, readonly) double red;
@property (nonatomic, assign, readonly) double green;
@property (nonatomic, assign, readonly) double blue;
+ (instancetype)accentWithID:(NSString *)identifier
                        name:(NSString *)name
                         red:(double)red
                       green:(double)green
                        blue:(double)blue;
@end

@interface KyoTokPetOption : NSObject
@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *name;
@property (nonatomic, copy, readonly) NSString *subtitle;
+ (instancetype)petWithID:(NSString *)identifier
                     name:(NSString *)name
                 subtitle:(NSString *)subtitle;
@end

@interface KyoTokAvatarShapeOption : NSObject
@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *name;
+ (instancetype)shapeWithID:(NSString *)identifier
                       name:(NSString *)name;
@end

@interface KyoTokAppIconOption : NSObject
@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *name;
@property (nonatomic, copy, readonly) NSString *bundleIconName;   // nil for default KyoTok Classic primary icon
@property (nonatomic, copy, readonly) NSString *previewFileName;
+ (instancetype)iconWithID:(NSString *)identifier
                      name:(NSString *)name
            bundleIconName:(NSString *)bundleIconName
           previewFileName:(NSString *)previewFileName;
@end

@interface KyoTokProfileEffectOption : NSObject
@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *name;
@property (nonatomic, copy, readonly) NSString *symbol;
+ (instancetype)effectWithID:(NSString *)identifier
                        name:(NSString *)name
                      symbol:(NSString *)symbol;
@end

@interface KyoTokNickGradientOption : NSObject
@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *name;
@property (nonatomic, copy, readonly) NSArray<NSNumber *> *hexColors;
+ (instancetype)gradientWithID:(NSString *)identifier
                          name:(NSString *)name
                     hexColors:(NSArray<NSNumber *> *)hexColors;
@end

extern CGPathRef KyoTokCopyAvatarShapePath(NSString *shapeID, CGRect bounds) CF_RETURNS_RETAINED;

@interface KyoTokSettings : NSObject
+ (NSArray<KyoTokSectionInfo *> *)allSections;
+ (KyoTokSectionInfo *)sectionForID:(NSString *)sectionID;
+ (NSArray<KyoTokSettingItem *> *)allItems;
+ (NSArray<KyoTokSettingItem *> *)itemsForSectionID:(NSString *)sectionID;
+ (KyoTokSettingItem *)itemForID:(NSString *)identifier;

+ (NSArray<KyoTokSettingItem *> *)liquidSuiteItems;
+ (BOOL)isLiquidSuiteEnabledForKey:(NSString *)subKey;
+ (BOOL)isLiquidSuiteExpanded;
+ (void)setLiquidSuiteExpanded:(BOOL)expanded;

+ (BOOL)boolForKey:(NSString *)identifier;
+ (void)setBool:(BOOL)value forKey:(NSString *)identifier;

// Floating Liquid Glass tab bar customization (live-applied on iOS 26+).
+ (NSString *)tabGlassStyle;            // @"clear" (default) or @"regular"
+ (void)setTabGlassStyle:(NSString *)style;
+ (NSString *)tabGlassTheme;            // @"auto" (default), @"dark", or @"light"
+ (void)setTabGlassTheme:(NSString *)theme;
+ (NSString *)tabGlassTintID;           // @"none" (default) or accent preset id
+ (void)setTabGlassTintID:(NSString *)tintID;
+ (double)tabGlassTintAlpha;            // 0.0..0.45 (default 0.0)
+ (void)setTabGlassTintAlpha:(double)alpha;
+ (double)tabGlassRadius;               // 0.0 = auto pill, or 18.0..34.0
+ (void)setTabGlassRadius:(double)radius;
+ (BOOL)tabGlassShadowEnabled;          // default YES
+ (void)setTabGlassShadowEnabled:(BOOL)enabled;
+ (BOOL)tabGlassPillEnabled;            // default YES
+ (void)setTabGlassPillEnabled:(BOOL)enabled;
+ (double)tabGlassPillAlpha;            // 0.08..0.45 (default 0.18)
+ (void)setTabGlassPillAlpha:(double)alpha;
+ (BOOL)tabGlassAutoFit;                // default YES
+ (void)setTabGlassAutoFit:(BOOL)autoFit;
+ (BOOL)isTabGlassCustomized;
+ (void)resetTabGlassSettings;
+ (NSString *)tabGlassSummary;

+ (double)savedPlaybackRate;
+ (void)setSavedPlaybackRate:(double)rate;

// Hold-to-speed gesture target rate (1.5 / 2.0 / 2.5 / 3.0).
+ (double)holdPlaybackRate;
+ (void)setHoldPlaybackRate:(double)rate;

// Local feed filters (stop-words / hashtags, max duration in sec, hide slideshows).
+ (NSString *)feedStopWords;
+ (void)setFeedStopWords:(NSString *)rawWords;
+ (NSArray<NSString *> *)feedStopWordTokens;
+ (NSInteger)feedMaxDurationSec;
+ (void)setFeedMaxDurationSec:(NSInteger)seconds;
+ (NSString *)feedFiltersSummary;

+ (NSArray<KyoTokRegionOption *> *)allRegions;
+ (KyoTokRegionOption *)regionForCode:(NSString *)code;
+ (NSString *)selectedRegionCode;
+ (void)setSelectedRegionCode:(NSString *)code;
+ (KyoTokRegionOption *)activeRegionOverride;

+ (NSArray<KyoTokAccentOption *> *)allAccents;
+ (KyoTokAccentOption *)accentForID:(NSString *)identifier;
+ (NSString *)selectedAccentID;
+ (void)setSelectedAccentID:(NSString *)identifier;
+ (KyoTokAccentOption *)activeAccentOption;

+ (NSArray<KyoTokPetOption *> *)allPets;
+ (KyoTokPetOption *)petForID:(NSString *)identifier;
+ (NSString *)selectedPetID;
+ (void)setSelectedPetID:(NSString *)identifier;
+ (KyoTokPetOption *)activePetOption;

+ (NSArray<KyoTokAvatarShapeOption *> *)allAvatarShapes;
+ (KyoTokAvatarShapeOption *)avatarShapeForID:(NSString *)identifier;
+ (NSString *)selectedAvatarShapeID;
+ (void)setSelectedAvatarShapeID:(NSString *)identifier;
+ (KyoTokAvatarShapeOption *)activeAvatarShapeOption;

+ (NSArray<KyoTokAppIconOption *> *)allAppIcons;
+ (KyoTokAppIconOption *)appIconForID:(NSString *)identifier;
+ (KyoTokAppIconOption *)appIconForBundleName:(NSString *)bundleIconName;
+ (NSString *)selectedAppIconID;
+ (void)setSelectedAppIconID:(NSString *)identifier;
+ (KyoTokAppIconOption *)activeAppIconOption;

+ (NSArray<KyoTokProfileEffectOption *> *)allProfileEffects;
+ (KyoTokProfileEffectOption *)profileEffectForID:(NSString *)identifier;
+ (NSString *)selectedProfileEffectID;
+ (void)setSelectedProfileEffectID:(NSString *)identifier;
+ (KyoTokProfileEffectOption *)activeProfileEffectOption;

// Nickname gradient presets and scope (@"all" default or @"mine").
+ (NSArray<KyoTokNickGradientOption *> *)allNickGradients;
+ (KyoTokNickGradientOption *)nickGradientForID:(NSString *)identifier;
+ (NSString *)selectedNickGradientID;
+ (void)setSelectedNickGradientID:(NSString *)identifier;
+ (KyoTokNickGradientOption *)activeNickGradientOption;
+ (NSString *)nickGradientScope;
+ (NSInteger)screenTimeLimitMinutes;
+ (void)setScreenTimeLimitMinutes:(NSInteger)minutes;
+ (NSArray<NSString *> *)customNickGradientHexColors;
+ (BOOL)setCustomNickGradientHexColors:(NSArray<NSString *> *)colors;
+ (void)setNickGradientScope:(NSString *)scope;

// Visual streak overlay settings (local display only; never alters server state).
+ (NSInteger)visualStreakDays;
+ (void)setVisualStreakDays:(NSInteger)days;
+ (NSString *)visualStreakMode;           // @"all" (default) or @"existing"
+ (void)setVisualStreakMode:(NSString *)mode;

// Auto-streak renewal settings (default fire emoji or user-selected TikTok sticker).
+ (NSString *)streakMode;                 // @"emoji" (default) or @"sticker"
+ (void)setStreakMode:(NSString *)mode;
+ (NSString *)streakEmoji;                // @"🔥" (default) or custom text/emoji
+ (void)setStreakEmoji:(NSString *)emoji;
+ (NSString *)streakStickerID;
+ (void)setStreakStickerID:(NSString *)stickerID;
+ (NSString *)streakStickerName;
+ (void)setStreakStickerName:(NSString *)name;
+ (NSString *)streakStickerURL;
+ (void)setStreakStickerURL:(NSString *)urlString;
+ (NSString *)streakSummary;
+ (BOOL)hasSentStreakTodayForConversationID:(NSString *)conversationID;
+ (void)markStreakSentForConversationID:(NSString *)conversationID;
+ (NSUInteger)streakSentTodayCount;
+ (void)clearStreakSentHistory;

+ (BOOL)hasSavedPetPosition;
+ (void)getSavedPetPositionX:(double *)outX y:(double *)outY;
+ (void)setSavedPetPositionX:(double)xFrac y:(double)yFrac;

+ (void)postPetEvent:(NSString *)event;

+ (NSArray<NSString *> *)quickSettingIDs;
+ (void)setQuickSettingIDs:(NSArray<NSString *> *)identifiers;

// Language (@"en" default, or @"ru") and first-launch onboarding state.
+ (NSString *)languageCode;
+ (NSString *)languageOverride;
+ (void)setLanguageCode:(NSString *)code;
+ (BOOL)isRussianLanguage;
+ (BOOL)hasCompletedOnboarding;
+ (void)setHasCompletedOnboarding:(BOOL)completed;

+ (NSString *)modVersion;
+ (NSString *)tiktokVersion;

+ (NSData *)settingsBackupDataWithError:(NSError **)error;
+ (BOOL)restoreSettingsBackupData:(NSData *)data error:(NSError **)error;
+ (void)resetAll;
@end
