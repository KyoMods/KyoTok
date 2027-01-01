#import "KyoTokSettings.h"
#import <math.h>

NSNotificationName const KyoTokSettingsDidChangeNotification = @"KyoTokSettingsDidChangeNotification";
NSString * const KyoTokChangedSettingKey = @"identifier";
NSNotificationName const KyoTokPetEventNotification = @"KyoTokPetEventNotification";
NSString * const KyoTokPetEventKey = @"event";
const NSUInteger KyoTokMaxQuickSettings = 4;

static NSString * const KyoTokQuickIDsDefaultsKey = @"KyoTok.quickSettingIDs";
static NSString * const KyoTokValuesDefaultsKey = @"KyoTok.quickSettingValues";
static NSString * const KyoTokSavedSpeedDefaultsKey = @"KyoTok.savedPlaybackRate";
static NSString * const KyoTokHoldSpeedDefaultsKey = @"KyoTok.holdPlaybackRate";
static NSString * const KyoTokFeedStopWordsDefaultsKey = @"KyoTok.feed.stopWords";
static NSString * const KyoTokFeedMaxDurationDefaultsKey = @"KyoTok.feed.maxDurationSec";
static NSString * const KyoTokRegionCodeDefaultsKey = @"KyoTok.regionCode";
static NSString * const KyoTokAccentIDDefaultsKey = @"KyoTok.accentID";
static NSString * const KyoTokPetIDDefaultsKey = @"KyoTok.petID";
static NSString * const KyoTokAvatarShapeIDDefaultsKey = @"KyoTok.avatarShapeID";
static NSString * const KyoTokAppIconIDDefaultsKey = @"KyoTok.appIconID";
static NSString * const KyoTokProfileEffectIDDefaultsKey = @"KyoTok.profileEffectID";
static NSString * const KyoTokNickGradientIDDefaultsKey = @"KyoTok.nickGradientID";
static NSString * const KyoTokNickGradientScopeDefaultsKey = @"KyoTok.nickGradientScope";
static NSString * const KyoTokCustomNickColorsDefaultsKey = @"KyoTok.nickGradientColors";
static KyoTokNickGradientOption *KyoTokCachedCustomNickOption;
static NSString * const KyoTokVisualStreakDaysDefaultsKey = @"KyoTok.visualStreakDays";
static NSString * const KyoTokVisualStreakModeDefaultsKey = @"KyoTok.visualStreakMode";
static NSString * const KyoTokStreakModeDefaultsKey = @"KyoTok.autoStreak.mode";
static NSString * const KyoTokStreakEmojiDefaultsKey = @"KyoTok.autoStreak.emoji";
static NSString * const KyoTokStreakStickerIDDefaultsKey = @"KyoTok.autoStreak.stickerID";
static NSString * const KyoTokStreakStickerNameDefaultsKey = @"KyoTok.autoStreak.stickerName";
static NSString * const KyoTokStreakStickerURLDefaultsKey = @"KyoTok.autoStreak.stickerURL";
static NSString * const KyoTokStreakSentDatesDefaultsKey = @"KyoTok.autoStreak.sentDates";
static NSString * const KyoTokPetPosXDefaultsKey = @"KyoTok.petPosX";
static NSString * const KyoTokPetPosYDefaultsKey = @"KyoTok.petPosY";
static NSString * const KyoTokTabGlassStyleKey = @"KyoTok.tabGlass.style";
static NSString * const KyoTokTabGlassThemeKey = @"KyoTok.tabGlass.theme";
static NSString * const KyoTokTabGlassTintIDKey = @"KyoTok.tabGlass.tintID";
static NSString * const KyoTokTabGlassTintAlphaKey = @"KyoTok.tabGlass.tintAlpha";
static NSString * const KyoTokTabGlassRadiusKey = @"KyoTok.tabGlass.radius";
static NSString * const KyoTokTabGlassShadowKey = @"KyoTok.tabGlass.shadowEnabled";
static NSString * const KyoTokTabGlassPillKey = @"KyoTok.tabGlass.pillEnabled";
static NSString * const KyoTokTabGlassPillAlphaKey = @"KyoTok.tabGlass.pillAlpha";
static NSString * const KyoTokTabGlassAutoFitKey = @"KyoTok.tabGlass.autoFit";
static NSString * const KyoTokLiquidSuiteExpandedKey = @"KyoTok.liquidSuite.expanded";
static NSString * const KyoTokLanguageDefaultsKey = @"KyoTok.language";
static NSString * const KyoTokScreenTimeLimitDefaultsKey = @"KyoTok.screenTimeLimitMinutes";
static NSString * const KyoTokOnboardingCompletedKey = @"KyoTok.onboardingCompleted";

@implementation KyoTokSectionInfo
@synthesize title = _title;
@synthesize subtitle = _subtitle;

- (NSString *)title {
    return KyoTokTr(_title);
}

- (NSString *)subtitle {
    return KyoTokTr(_subtitle);
}

+ (instancetype)sectionWithID:(NSString *)identifier
                        title:(NSString *)title
                     subtitle:(NSString *)subtitle
                       symbol:(NSString *)symbol {
    KyoTokSectionInfo *section = [KyoTokSectionInfo new];
    section->_identifier = [identifier copy];
    section->_title = [title copy];
    section->_subtitle = [subtitle copy];
    section->_symbol = [symbol copy];
    return section;
}

@end

@implementation KyoTokSettingItem
@synthesize title = _title;
@synthesize subtitle = _subtitle;

- (NSString *)title {
    return KyoTokTr(_title);
}

- (NSString *)subtitle {
    return KyoTokTr(_subtitle);
}

+ (instancetype)itemWithID:(NSString *)identifier
                 sectionID:(NSString *)sectionID
                     title:(NSString *)title
                  subtitle:(NSString *)subtitle
                    symbol:(NSString *)symbol
              defaultValue:(BOOL)defaultValue {
    KyoTokSettingItem *item = [KyoTokSettingItem new];
    item->_identifier = [identifier copy];
    item->_sectionID = [sectionID copy];
    item->_title = [title copy];
    item->_subtitle = [subtitle copy];
    item->_symbol = [symbol copy];
    item->_defaultValue = defaultValue;
    return item;
}

@end

@implementation KyoTokRegionOption
@synthesize name = _name;

- (NSString *)name {
    return KyoTokTr(_name);
}

+ (instancetype)regionWithCode:(NSString *)code
                          flag:(NSString *)flag
                          name:(NSString *)name
                           mcc:(NSString *)mcc
                           mnc:(NSString *)mnc
                   carrierName:(NSString *)carrierName {
    KyoTokRegionOption *opt = [KyoTokRegionOption new];
    opt->_code = [code copy];
    opt->_flag = [flag copy];
    opt->_name = [name copy];
    opt->_mcc = [mcc copy];
    opt->_mnc = [mnc copy];
    opt->_carrierName = [carrierName copy];
    return opt;
}

@end

@implementation KyoTokAccentOption
@synthesize name = _name;

- (NSString *)name {
    return KyoTokTr(_name);
}

+ (instancetype)accentWithID:(NSString *)identifier
                        name:(NSString *)name
                         red:(double)red
                       green:(double)green
                        blue:(double)blue {
    KyoTokAccentOption *opt = [KyoTokAccentOption new];
    opt->_identifier = [identifier copy];
    opt->_name = [name copy];
    opt->_red = red;
    opt->_green = green;
    opt->_blue = blue;
    return opt;
}

@end

@implementation KyoTokPetOption
@synthesize name = _name;
@synthesize subtitle = _subtitle;

- (NSString *)name {
    return KyoTokTr(_name);
}

- (NSString *)subtitle {
    return KyoTokTr(_subtitle);
}

+ (instancetype)petWithID:(NSString *)identifier
                     name:(NSString *)name
                 subtitle:(NSString *)subtitle {
    KyoTokPetOption *opt = [KyoTokPetOption new];
    opt->_identifier = [identifier copy];
    opt->_name = [name copy];
    opt->_subtitle = [subtitle copy];
    return opt;
}

@end

@implementation KyoTokAvatarShapeOption
@synthesize name = _name;

- (NSString *)name {
    return KyoTokTr(_name);
}

+ (instancetype)shapeWithID:(NSString *)identifier
                       name:(NSString *)name {
    KyoTokAvatarShapeOption *opt = [KyoTokAvatarShapeOption new];
    opt->_identifier = [identifier copy];
    opt->_name = [name copy];
    return opt;
}

@end

@implementation KyoTokAppIconOption
@synthesize name = _name;

- (NSString *)name {
    return KyoTokTr(_name);
}

+ (instancetype)iconWithID:(NSString *)identifier
                      name:(NSString *)name
            bundleIconName:(NSString *)bundleIconName
           previewFileName:(NSString *)previewFileName {
    KyoTokAppIconOption *opt = [KyoTokAppIconOption new];
    opt->_identifier = [identifier copy];
    opt->_name = [name copy];
    opt->_bundleIconName = [bundleIconName copy];
    opt->_previewFileName = [previewFileName copy];
    return opt;
}

@end

@implementation KyoTokProfileEffectOption
@synthesize name = _name;

- (NSString *)name {
    return KyoTokTr(_name);
}

+ (instancetype)effectWithID:(NSString *)identifier
                        name:(NSString *)name
                      symbol:(NSString *)symbol {
    KyoTokProfileEffectOption *opt = [KyoTokProfileEffectOption new];
    opt->_identifier = [identifier copy];
    opt->_name = [name copy];
    opt->_symbol = [symbol copy];
    return opt;
}

@end

@implementation KyoTokNickGradientOption
@synthesize name = _name;

- (NSString *)name {
    return KyoTokTr(_name);
}

+ (instancetype)gradientWithID:(NSString *)identifier
                          name:(NSString *)name
                     hexColors:(NSArray<NSNumber *> *)hexColors {
    KyoTokNickGradientOption *opt = [KyoTokNickGradientOption new];
    opt->_identifier = [identifier copy];
    opt->_name = [name copy];
    opt->_hexColors = [hexColors copy];
    return opt;
}

@end

static void KyoTokAppendRoundedPolygon(CGMutablePathRef path,
                                       const CGPoint *pts,
                                       NSUInteger count,
                                       CGFloat cornerRadius) {
    if (count < 3) return;
    CGPoint last = pts[count - 1];
    CGPoint first = pts[0];
    CGPoint startMid = CGPointMake((last.x + first.x) * 0.5, (last.y + first.y) * 0.5);
    CGPathMoveToPoint(path, NULL, startMid.x, startMid.y);
    for (NSUInteger i = 0; i < count; i++) {
        CGPoint pCurr = pts[i];
        CGPoint pNext = pts[(i + 1) % count];
        CGPathAddArcToPoint(path, NULL, pCurr.x, pCurr.y, pNext.x, pNext.y, cornerRadius);
    }
    CGPathCloseSubpath(path);
}

CGPathRef KyoTokCopyAvatarShapePath(NSString *shapeID, CGRect bounds) {
    CGFloat w = CGRectGetWidth(bounds);
    CGFloat h = CGRectGetHeight(bounds);
    CGFloat minDim = MIN(w, h);
    if (minDim <= 1.0) {
        return CGPathCreateWithRect(bounds, NULL);
    }

    CGFloat cx = CGRectGetMidX(bounds);
    CGFloat cy = CGRectGetMidY(bounds);
    CGFloat r = minDim * 0.5;

    if ([shapeID isEqualToString:@"hexagon"]) {
        CGPoint pts[6];
        for (int i = 0; i < 6; i++) {
            // Pointy-top regular hexagon for crisp vertical avatar framing.
            CGFloat angle = (CGFloat)M_PI / 3.0 * (CGFloat)i - (CGFloat)M_PI_2;
            pts[i] = CGPointMake(cx + r * 0.99 * cos(angle), cy + r * 0.99 * sin(angle));
        }
        CGMutablePathRef path = CGPathCreateMutable();
        KyoTokAppendRoundedPolygon(path, pts, 6, minDim * 0.11);
        return path;
    }

    if ([shapeID isEqualToString:@"diamond"]) {
        CGPoint pts[4] = {
            CGPointMake(cx, cy - r * 0.98),
            CGPointMake(cx + r * 0.98, cy),
            CGPointMake(cx, cy + r * 0.98),
            CGPointMake(cx - r * 0.98, cy),
        };
        CGMutablePathRef path = CGPathCreateMutable();
        KyoTokAppendRoundedPolygon(path, pts, 4, minDim * 0.15);
        return path;
    }

    if ([shapeID isEqualToString:@"heart"]) {
        CGFloat ox = cx - r;
        CGFloat oy = cy - r;
        CGFloat s = minDim;
        CGMutablePathRef path = CGPathCreateMutable();
        CGPathMoveToPoint(path, NULL, ox + s * 0.50, oy + s * 0.91);
        CGPathAddCurveToPoint(path, NULL,
                              ox + s * 0.14, oy + s * 0.69,
                              ox + s * 0.02, oy + s * 0.45,
                              ox + s * 0.05, oy + s * 0.27);
        CGPathAddCurveToPoint(path, NULL,
                              ox + s * 0.08, oy + s * 0.10,
                              ox + s * 0.26, oy + s * 0.04,
                              ox + s * 0.39, oy + s * 0.12);
        CGPathAddCurveToPoint(path, NULL,
                              ox + s * 0.45, oy + s * 0.16,
                              ox + s * 0.48, oy + s * 0.22,
                              ox + s * 0.50, oy + s * 0.27);
        CGPathAddCurveToPoint(path, NULL,
                              ox + s * 0.52, oy + s * 0.22,
                              ox + s * 0.55, oy + s * 0.16,
                              ox + s * 0.61, oy + s * 0.12);
        CGPathAddCurveToPoint(path, NULL,
                              ox + s * 0.74, oy + s * 0.04,
                              ox + s * 0.92, oy + s * 0.10,
                              ox + s * 0.95, oy + s * 0.27);
        CGPathAddCurveToPoint(path, NULL,
                              ox + s * 0.98, oy + s * 0.45,
                              ox + s * 0.86, oy + s * 0.69,
                              ox + s * 0.50, oy + s * 0.91);
        CGPathCloseSubpath(path);
        return path;
    }

    if ([shapeID isEqualToString:@"wavy"]) {
        // Material 3 Expressive 9-lobe wavy circle (smooth polar sinusoid, top lobe centered at 12 o'clock).
        const NSInteger samples = 240;
        CGMutablePathRef path = CGPathCreateMutable();
        for (NSInteger i = 0; i < samples; i++) {
            CGFloat t = (CGFloat)i / (CGFloat)samples;
            CGFloat angle = t * (CGFloat)(2.0 * M_PI) - (CGFloat)M_PI_2;
            CGFloat radius = r * (0.895 + 0.085 * cos(9.0 * (angle + (CGFloat)M_PI_2)));
            CGFloat x = cx + radius * cos(angle);
            CGFloat y = cy + radius * sin(angle);
            if (i == 0) {
                CGPathMoveToPoint(path, NULL, x, y);
            } else {
                CGPathAddLineToPoint(path, NULL, x, y);
            }
        }
        CGPathCloseSubpath(path);
        return path;
    }

    if ([shapeID isEqualToString:@"squircle"]) {
        return CGPathCreateWithRoundedRect(bounds, minDim * 0.30, minDim * 0.30, NULL);
    }

    if ([shapeID isEqualToString:@"rounded"]) {
        return CGPathCreateWithRoundedRect(bounds, minDim * 0.18, minDim * 0.18, NULL);
    }

    return CGPathCreateWithEllipseInRect(CGRectMake(cx - r, cy - r, minDim, minDim), NULL);
}

@implementation KyoTokSettings

+ (NSArray<KyoTokSectionInfo *> *)allSections {
    static NSArray<KyoTokSectionInfo *> *sections;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sections = @[
            [KyoTokSectionInfo sectionWithID:@"feed"
                                       title:@"Лента"
                                    subtitle:@"Фильтры, комментарии, числа и даты"
                                      symbol:@"play.rectangle"],
            [KyoTokSectionInfo sectionWithID:@"reposts"
                                       title:@"Репосты"
                                    subtitle:@"Автоматизация своих видео и фильтры"
                                      symbol:@"arrow.2.squarepath"],
            [KyoTokSectionInfo sectionWithID:@"download"
                                       title:@"Загрузки"
                                    subtitle:@"Без логотипа и копирование текста"
                                      symbol:@"arrow.down.circle"],
            [KyoTokSectionInfo sectionWithID:@"player"
                                       title:@"Плеер"
                                    subtitle:@"Скорость, фон, прокрутка и камера"
                                      symbol:@"play.circle"],
            [KyoTokSectionInfo sectionWithID:@"privacy"
                                       title:@"Приватность"
                                    subtitle:@"Призрак, время, огоньки и регион"
                                      symbol:@"eye.slash"],
            [KyoTokSectionInfo sectionWithID:@"appearance"
                                       title:@"Оформление"
                                    subtitle:@"Баннер, эффекты, питомец, иконки и док"
                                      symbol:@"paintpalette"],
            [KyoTokSectionInfo sectionWithID:@"system"
                                       title:@"Система"
                                    subtitle:@"Запросы оценок и сброс"
                                      symbol:@"gearshape"],
            [KyoTokSectionInfo sectionWithID:@"experimental"
                                       title:@"Экспериментально"
                                    subtitle:@"Стеклянный редизайн и опции TikTok"
                                      symbol:@"flask"],
        ];
    });
    return sections;
}

+ (KyoTokSectionInfo *)sectionForID:(NSString *)sectionID {
    for (KyoTokSectionInfo *section in [self allSections]) {
        if ([section.identifier isEqualToString:sectionID]) {
            return section;
        }
    }
    return nil;
}

+ (NSArray<KyoTokSettingItem *> *)allItems {
    static NSArray<KyoTokSettingItem *> *items;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        items = @[
            // Лента
            [KyoTokSettingItem itemWithID:@"adblock"
                                sectionID:@"feed"
                                    title:@"Без рекламы"
                                 subtitle:@"Скрывать промо в ленте и при старте"
                                   symbol:@"hand.raised.slash"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"hide_live"
                                sectionID:@"feed"
                                    title:@"Без эфиров"
                                 subtitle:@"Пропускать прямые трансляции"
                                   symbol:@"video.slash"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"hide_shop_promo"
                                sectionID:@"feed"
                                    title:@"Без магазина и опросов"
                                 subtitle:@"Скрывать корзины, промо и опросы в ленте"
                                   symbol:@"cart.badge.minus"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"feed_filters"
                                sectionID:@"feed"
                                    title:@"Фильтры ленты"
                                 subtitle:@"Стоп-слова, лимит длины и пропуск слайдшоу"
                                   symbol:@"line.3.horizontal.decrease.circle"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"clean_feed"
                                sectionID:@"feed"
                                    title:@"Чистый экран"
                                 subtitle:@"Скрыть кнопки и подписи поверх видео"
                                   symbol:@"rectangle"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"confirm_like"
                                sectionID:@"feed"
                                    title:@"Подтверждать лайк"
                                 subtitle:@"Спрашивать перед постановкой лайка"
                                   symbol:@"heart"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"confirm_follow"
                                sectionID:@"feed"
                                    title:@"Подтверждать подписку"
                                 subtitle:@"Спрашивать перед нажатием «+»"
                                   symbol:@"person.badge.plus"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"full_numbers"
                                sectionID:@"feed"
                                    title:@"Точные числа"
                                 subtitle:@"Показывать 12 483 вместо 12.5K"
                                   symbol:@"number"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"exact_dates"
                                sectionID:@"feed"
                                    title:@"Точные даты"
                                 subtitle:@"Дата и время вместо «2д»"
                                   symbol:@"calendar"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"comment_search"
                                sectionID:@"feed"
                                    title:@"Поиск по комментариям"
                                 subtitle:@"Кнопка поиска в шторке комментариев"
                                   symbol:@"magnifyingglass"
                             defaultValue:YES],
            [KyoTokSettingItem itemWithID:@"show_disliked_comments"
                                sectionID:@"feed"
                                    title:@"Не скрывать дизлайкнутые"
                                 subtitle:@"Показывать свёрнутые комментарии"
                                   symbol:@"hand.thumbsdown"
                             defaultValue:NO],

            // Репосты (нативные фичи TikTok включены автоматически и скрыты из настроек)
            [KyoTokSettingItem itemWithID:@"confirm_repost"
                                sectionID:@"reposts"
                                    title:@"Подтверждать репост"
                                 subtitle:@"Спрашивать перед ручным репостом видео"
                                   symbol:@"checkmark.shield"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"auto_repost_own"
                                sectionID:@"reposts"
                                    title:@"Авторепост своих видео"
                                 subtitle:@"Автоматически репостить после публикации"
                                   symbol:@"arrow.2.squarepath"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"auto_like_own"
                                sectionID:@"reposts"
                                    title:@"Автолайк своих видео"
                                 subtitle:@"Автоматически лайкать после публикации"
                                   symbol:@"heart.fill"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"repost_filter_non_following"
                                sectionID:@"reposts"
                                    title:@"Только от подписок"
                                 subtitle:@"Скрывать репосты незнакомых авторов"
                                   symbol:@"person.2.slash"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"repost_hide_dm_tag"
                                sectionID:@"reposts"
                                    title:@"Без метки репоста в ЛС"
                                 subtitle:@"Не показывать метку репоста в переписке"
                                   symbol:@"eye.slash.circle"
                             defaultValue:NO],

            // Загрузки и текст
            [KyoTokSettingItem itemWithID:@"no_watermark"
                                sectionID:@"download"
                                    title:@"Без водяного знака"
                                 subtitle:@"Сохранять видео и фото без логотипа"
                                   symbol:@"arrow.down.circle"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"force_download"
                                sectionID:@"download"
                                    title:@"Снять запрет скачивания"
                                 subtitle:@"Разрешить сохранение любых роликов"
                                   symbol:@"lock.open"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"copy_text"
                                sectionID:@"download"
                                    title:@"Копирование текста"
                                 subtitle:@"Удержание на описании или комментарии"
                                   symbol:@"doc.on.doc"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"clean_share_links"
                                sectionID:@"download"
                                    title:@"Чистые ссылки"
                                 subtitle:@"Убирать трекинг-параметры при копировании"
                                   symbol:@"link"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"media_export"
                                sectionID:@"download"
                                    title:@"Меню скачивания"
                                 subtitle:@"Выбирать качество видео и сохранять фото или свой оригинальный звук"
                                   symbol:@"music.note.list"
                             defaultValue:YES],

            // Плеер и плавность
            [KyoTokSettingItem itemWithID:@"auto_scroll"
                                sectionID:@"player"
                                    title:@"Автопрокрутка"
                                 subtitle:@"Следующий ролик после окончания"
                                   symbol:@"arrow.up.arrow.down"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"remember_speed"
                                sectionID:@"player"
                                    title:@"Запоминать скорость"
                                 subtitle:@"Сохранять 1.5× / 2× между видео"
                                   symbol:@"gauge.with.needle"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"hold_speed_enabled"
                                sectionID:@"player"
                                    title:@"Удержание для скорости"
                                 subtitle:@"Зажми край видео для 1.5×–3× скорости"
                                   symbol:@"forward.fill"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"mute_on_launch"
                                sectionID:@"player"
                                    title:@"Тихий старт"
                                 subtitle:@"Запускать без звука до нажатия громкости"
                                   symbol:@"speaker.slash"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"background_play"
                                sectionID:@"player"
                                    title:@"Фоновый режим"
                                 subtitle:@"Продолжать звук при сворачивании"
                                   symbol:@"play.square.stack"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"fill_screen"
                                sectionID:@"player"
                                    title:@"Заполнение экрана"
                                 subtitle:@"Масштабировать без чёрных полос"
                                   symbol:@"arrow.up.left.and.arrow.down.right"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"camera_60fps"
                                sectionID:@"player"
                                    title:@"Камера 60 FPS"
                                 subtitle:@"Съёмка с частотой 60 кадров/с"
                                   symbol:@"camera.aperture"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"anti_hdr"
                                sectionID:@"player"
                                    title:@"Анти-HDR"
                                 subtitle:@"Отключить повышенную яркость HDR"
                                   symbol:@"sun.max"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"promotion_120"
                                sectionID:@"player"
                                    title:@"120 Гц ProMotion"
                                 subtitle:@"Частота интерфейса до 120 FPS"
                                   symbol:@"bolt"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"fast_mode"
                                sectionID:@"player"
                                    title:@"Быстрый режим"
                                 subtitle:@"Меньше задержек на переходах"
                                   symbol:@"hare"
                             defaultValue:NO],

            // Приватность и регион
            [KyoTokSettingItem itemWithID:@"ghost_read"
                                sectionID:@"privacy"
                                    title:@"Призрак (чтение)"
                                 subtitle:@"Не отправлять отметку о прочтении"
                                   symbol:@"eye.slash"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"ghost_typing"
                                sectionID:@"privacy"
                                    title:@"Скрыть «печатает…»"
                                 subtitle:@"Не показывать статус набора в чатах"
                                   symbol:@"ellipsis.bubble"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"chat_timestamps"
                                sectionID:@"privacy"
                                    title:@"Время сообщений"
                                 subtitle:@"Показывать ЧЧ:ММ у каждого сообщения"
                                   symbol:@"clock"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"anti_revoke_dm"
                                sectionID:@"privacy"
                                    title:@"Анти-удаление ЛС"
                                 subtitle:@"Хранить входящие сообщения с пометкой об удалении"
                                   symbol:@"arrow.uturn.backward.circle"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"disable_dm_video_stack"
                                sectionID:@"privacy"
                                    title:@"Без стопки видео в ЛС"
                                 subtitle:@"Показывать присланные видео по отдельности"
                                   symbol:@"rectangle.stack.badge.minus"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"safari_links"
                                sectionID:@"privacy"
                                    title:@"Ссылки в Safari"
                                 subtitle:@"Открывать внешние сайты в браузере"
                                   symbol:@"safari"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"auto_streak"
                                sectionID:@"privacy"
                                    title:@"Автопродление огоньков"
                                 subtitle:@"Отправлять стик всем с огоньком при входе"
                                   symbol:@"flame"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"visual_streaks"
                                sectionID:@"privacy"
                                    title:@"Визуальные огоньки"
                                 subtitle:@"Показать выбранные дни на огоньках локально"
                                   symbol:@"flame.fill"
                             defaultValue:NO],

            // Оформление
            [KyoTokSettingItem itemWithID:@"pet_enabled"
                                sectionID:@"appearance"
                                    title:@"Питомец"
                                 subtitle:@"Пиксельный спутник в ленте и баннере"
                                   symbol:@"pawprint"
                             defaultValue:YES],
            [KyoTokSettingItem itemWithID:@"pet_gravity"
                                sectionID:@"appearance"
                                    title:@"Гравитация питомца"
                                 subtitle:@"Падает и приземляется на текст и края панелей"
                                   symbol:@"arrow.down.to.line"
                             defaultValue:YES],
            [KyoTokSettingItem itemWithID:@"banner_snow"
                                sectionID:@"appearance"
                                    title:@"Снег на баннере"
                                 subtitle:@"Интерактивный снегопад и сугроб"
                                   symbol:@"snowflake"
                             defaultValue:YES],
            [KyoTokSettingItem itemWithID:@"oled_dim"
                                sectionID:@"appearance"
                                    title:@"Защита OLED"
                                 subtitle:@"Приглушить яркость панелей и иконок"
                                   symbol:@"moon"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"rounded_covers"
                                sectionID:@"appearance"
                                    title:@"Скруглённые обложки"
                                 subtitle:@"Мягкие углы превью в профиле"
                                   symbol:@"rectangle.roundedtop"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"nick_gradient"
                                sectionID:@"appearance"
                                    title:@"Градиент ников"
                                 subtitle:@"Цветной градиент для имён пользователей"
                                   symbol:@"textformat"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"nick_gradient_shimmer"
                                sectionID:@"appearance"
                                    title:@"Мерцание ников"
                                 subtitle:@"Мягкий блик поверх градиента"
                                   symbol:@"sparkles"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"liquid_glass_tabbar"
                                sectionID:@"appearance"
                                    title:@"Liquid Glass"
                                 subtitle:@"Плавающее стекло дока (iOS 26+)"
                                   symbol:@"square.bottomthird.inset.filled"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"tabbar_matte_blur"
                                sectionID:@"appearance"
                                    title:@"Мат и блюр дока"
                                 subtitle:@"Матовая подложка под нижним баром"
                                   symbol:@"rectangle.bottomthird.inset.filled"
                             defaultValue:NO],

            // Система
            // Keep the original backup key for existing Inbox lock preferences.
            [KyoTokSettingItem itemWithID:@"lock_settings_faceid"
                                sectionID:@"system"
                                    title:@"Face ID для Входящих"
                                 subtitle:@"Защищать Входящие и переписку биометрией или кодом-паролем"
                                   symbol:@"faceid"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"lock_kyotok_settings_faceid"
                                sectionID:@"system"
                                    title:@"Face ID для настроек KyoTok"
                                 subtitle:@"Запрашивать биометрию или код-пароль при открытии настроек KyoTok"
                                   symbol:@"faceid"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"block_force_update"
                                sectionID:@"system"
                                    title:@"Блок обновлений"
                                 subtitle:@"Скрывать принудительные окна обновления TikTok"
                                   symbol:@"xmark.octagon"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"quiet_storekit"
                                sectionID:@"system"
                                    title:@"Без окон оценки"
                                 subtitle:@"Отключить системные запросы рейтинга"
                                   symbol:@"bell.slash"
                             defaultValue:NO],

            // Экспериментально
            [KyoTokSettingItem itemWithID:@"exp_slide_haptic"
                                sectionID:@"experimental"
                                    title:@"Вибро при свайпе"
                                 subtitle:@"Тактильный отклик в ленте и вкладках"
                                   symbol:@"iphone.radiowaves.left.and.right"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"exp_panel_retrospect"
                                sectionID:@"experimental"
                                    title:@"Выбор фото при публикации"
                                 subtitle:@"Классическая панель выбора клипов"
                                   symbol:@"photo.on.rectangle.angled"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"exp_glass_panels"
                                sectionID:@"experimental"
                                    title:@"Стекло панелей"
                                 subtitle:@"Нативные шторы, меню, поповеры и диалоги"
                                   symbol:@"square.on.square.dashed"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"exp_hide_visual_search"
                                sectionID:@"experimental"
                                    title:@"Чистый плеер"
                                 subtitle:@"Скрыть «Найти по изображению» на паузе"
                                   symbol:@"viewfinder"
                             defaultValue:NO],

            // Liquid Glass TikTok (раскрывающаяся группа в «Экспериментально»)
            [KyoTokSettingItem itemWithID:@"lg_tiktok_master"
                                sectionID:@"liquid_suite_master"
                                    title:@"Liquid Glass TikTok"
                                 subtitle:@"Экспериментальный редизайн панелей и кнопок"
                                   symbol:@"square.stack.3d.up"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"lg_side_drawer"
                                sectionID:@"liquid_suite"
                                    title:@"Боковое меню"
                                 subtitle:@"Дымчатая стеклянная шторка профиля и пилюли"
                                   symbol:@"sidebar.right"
                             defaultValue:YES],
            [KyoTokSettingItem itemWithID:@"lg_comments"
                                sectionID:@"liquid_suite"
                                    title:@"Комментарии"
                                 subtitle:@"Стеклянная шторка и поле ввода комментариев"
                                   symbol:@"text.bubble"
                             defaultValue:YES],
            [KyoTokSettingItem itemWithID:@"lg_panels"
                                sectionID:@"liquid_suite"
                                    title:@"Шторы и меню TUX"
                                 subtitle:@"Меню, диалоги, поповеры и модалки"
                                   symbol:@"macwindow"
                             defaultValue:YES],
            [KyoTokSettingItem itemWithID:@"lg_share_sheet"
                                sectionID:@"liquid_suite"
                                    title:@"Меню «Поделиться»"
                                 subtitle:@"Панель отправки и нижние листы действий"
                                   symbol:@"square.and.arrow.up"
                             defaultValue:YES],
            [KyoTokSettingItem itemWithID:@"lg_chat_chrome"
                                sectionID:@"liquid_suite"
                                    title:@"Чаты (шапка и ввод)"
                                 subtitle:@"Стеклянное поле сообщения и верхняя панель"
                                   symbol:@"message"
                             defaultValue:YES],
            [KyoTokSettingItem itemWithID:@"lg_profile_header"
                                sectionID:@"liquid_suite"
                                    title:@"Кнопки и верх профиля"
                                 subtitle:@"Пилюли навигации и кнопки шапки профиля"
                                   symbol:@"person.crop.square"
                             defaultValue:YES],
            [KyoTokSettingItem itemWithID:@"lg_feed_top"
                                sectionID:@"liquid_suite"
                                    title:@"Верх ленты"
                                 subtitle:@"Пилюли LIVE, поиска и вкладок сверху"
                                   symbol:@"rectangle.topthird.inset.filled"
                             defaultValue:YES],
            [KyoTokSettingItem itemWithID:@"lg_search_bar"
                                sectionID:@"liquid_suite"
                                    title:@"Строка поиска"
                                 subtitle:@"Стеклянная капсула поля поиска"
                                   symbol:@"magnifyingglass"
                             defaultValue:YES],
            [KyoTokSettingItem itemWithID:@"lg_inbox_chrome"
                                sectionID:@"liquid_suite"
                                    title:@"Входящие"
                                 subtitle:@"Верхняя панель, фильтры и вкладки чатов"
                                   symbol:@"tray"
                             defaultValue:YES],
            [KyoTokSettingItem itemWithID:@"lg_settings_pages"
                                sectionID:@"liquid_suite"
                                    title:@"Страницы настроек"
                                 subtitle:@"Дымчатое стекло и навигация в настройках TikTok"
                                   symbol:@"gearshape.2"
                             defaultValue:YES],
            [KyoTokSettingItem itemWithID:@"lg_feed_rail"
                                sectionID:@"liquid_suite"
                                    title:@"Кнопки справа в ленте"
                                 subtitle:@"Стеклянные кружки под лайк, комменты и репост"
                                   symbol:@"heart.circle"
                             defaultValue:NO],
            [KyoTokSettingItem itemWithID:@"lg_floating_pills"
                                sectionID:@"liquid_suite"
                                    title:@"Тосты и кнопки"
                                 subtitle:@"Риск белых плашек (Button, Toast, Notice)"
                                   symbol:@"exclamationmark.bubble"
                             defaultValue:NO],
        ];
    });
    return items;
}

+ (NSArray<KyoTokSettingItem *> *)itemsForSectionID:(NSString *)sectionID {
    NSMutableArray<KyoTokSettingItem *> *result = [NSMutableArray array];
    for (KyoTokSettingItem *item in [self allItems]) {
        if ([item.sectionID isEqualToString:sectionID]) {
            [result addObject:item];
        }
    }
    return [result copy];
}

+ (KyoTokSettingItem *)itemForID:(NSString *)identifier {
    for (KyoTokSettingItem *item in [self allItems]) {
        if ([item.identifier isEqualToString:identifier]) {
            return item;
        }
    }
    return nil;
}

+ (NSArray<KyoTokRegionOption *> *)allRegions {
    static NSArray<KyoTokRegionOption *> *regions;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        regions = @[
            [KyoTokRegionOption regionWithCode:@""   flag:@"🌐" name:@"По умолчанию"    mcc:@""    mnc:@""   carrierName:@""],
            [KyoTokRegionOption regionWithCode:@"US" flag:@"🇺🇸" name:@"США"             mcc:@"310" mnc:@"410" carrierName:@"AT&T"],
            [KyoTokRegionOption regionWithCode:@"GB" flag:@"🇬🇧" name:@"Великобритания"  mcc:@"234" mnc:@"15"  carrierName:@"Vodafone UK"],
            [KyoTokRegionOption regionWithCode:@"DE" flag:@"🇩🇪" name:@"Германия"        mcc:@"262" mnc:@"01"  carrierName:@"Telekom.de"],
            [KyoTokRegionOption regionWithCode:@"JP" flag:@"🇯🇵" name:@"Япония"          mcc:@"440" mnc:@"10"  carrierName:@"NTT DOCOMO"],
            [KyoTokRegionOption regionWithCode:@"KR" flag:@"🇰🇷" name:@"Южная Корея"     mcc:@"450" mnc:@"05"  carrierName:@"SKTelecom"],
            [KyoTokRegionOption regionWithCode:@"FR" flag:@"🇫🇷" name:@"Франция"         mcc:@"208" mnc:@"01"  carrierName:@"Orange F"],
            [KyoTokRegionOption regionWithCode:@"CA" flag:@"🇨🇦" name:@"Канада"          mcc:@"302" mnc:@"720" carrierName:@"Rogers"],
            [KyoTokRegionOption regionWithCode:@"PL" flag:@"🇵🇱" name:@"Польша"          mcc:@"260" mnc:@"01"  carrierName:@"Plus"],
            [KyoTokRegionOption regionWithCode:@"TR" flag:@"🇹🇷" name:@"Турция"          mcc:@"286" mnc:@"01"  carrierName:@"Turkcell"],
            [KyoTokRegionOption regionWithCode:@"KZ" flag:@"🇰🇿" name:@"Казахстан"       mcc:@"401" mnc:@"02"  carrierName:@"Kcell"],
            [KyoTokRegionOption regionWithCode:@"UA" flag:@"🇺🇦" name:@"Украина"         mcc:@"255" mnc:@"03"  carrierName:@"Kyivstar"],
            [KyoTokRegionOption regionWithCode:@"BR" flag:@"🇧🇷" name:@"Бразилия"        mcc:@"724" mnc:@"06"  carrierName:@"Vivo"],
        ];
    });
    return regions;
}

+ (KyoTokRegionOption *)regionForCode:(NSString *)code {
    NSString *target = code ?: @"";
    for (KyoTokRegionOption *opt in [self allRegions]) {
        if ([opt.code caseInsensitiveCompare:target] == NSOrderedSame) {
            return opt;
        }
    }
    return [self allRegions].firstObject;
}

static NSString *KyoTokCachedRegionCode = nil;

+ (NSString *)selectedRegionCode {
    @synchronized(self) {
        if (!KyoTokCachedRegionCode) {
            NSString *stored = [NSUserDefaults.standardUserDefaults stringForKey:KyoTokRegionCodeDefaultsKey];
            KyoTokCachedRegionCode = [self regionForCode:stored].code ?: @"";
        }
        return KyoTokCachedRegionCode;
    }
}

+ (void)setSelectedRegionCode:(NSString *)code {
    KyoTokRegionOption *opt = [self regionForCode:code];
    NSString *normalized = opt.code ?: @"";
    @synchronized(self) {
        KyoTokCachedRegionCode = [normalized copy];
        NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
        if (normalized.length > 0) {
            [defaults setObject:normalized forKey:KyoTokRegionCodeDefaultsKey];
        } else {
            [defaults removeObjectForKey:KyoTokRegionCodeDefaultsKey];
        }
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"region_code" }];
    });
}

+ (KyoTokRegionOption *)activeRegionOverride {
    NSString *code = [self selectedRegionCode];
    if (code.length == 0) return nil;
    return [self regionForCode:code];
}

+ (NSArray<KyoTokAccentOption *> *)allAccents {
    static NSArray<KyoTokAccentOption *> *accents;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        accents = @[
            [KyoTokAccentOption accentWithID:@"silver"   name:@"Лёд"      red:0.88 green:0.92 blue:0.97],
            [KyoTokAccentOption accentWithID:@"sapphire" name:@"Сапфир"   red:0.32 green:0.60 blue:0.98],
            [KyoTokAccentOption accentWithID:@"mint"     name:@"Мята"     red:0.22 green:0.78 blue:0.60],
            [KyoTokAccentOption accentWithID:@"coral"    name:@"Коралл"   red:0.91 green:0.44 blue:0.33],
            [KyoTokAccentOption accentWithID:@"amber"    name:@"Янтарь"   red:0.95 green:0.68 blue:0.22],
            [KyoTokAccentOption accentWithID:@"rose"     name:@"Роза"     red:0.92 green:0.35 blue:0.50],
        ];
    });
    return accents;
}

+ (KyoTokAccentOption *)accentForID:(NSString *)identifier {
    if (identifier.length > 0) {
        for (KyoTokAccentOption *opt in [self allAccents]) {
            if ([opt.identifier isEqualToString:identifier]) {
                return opt;
            }
        }
    }
    return [self allAccents].firstObject;
}

static NSString *KyoTokCachedAccentID = nil;

+ (NSString *)selectedAccentID {
    @synchronized(self) {
        if (!KyoTokCachedAccentID) {
            NSString *stored = [NSUserDefaults.standardUserDefaults stringForKey:KyoTokAccentIDDefaultsKey];
            KyoTokCachedAccentID = [self accentForID:stored].identifier ?: @"silver";
        }
        return KyoTokCachedAccentID;
    }
}

+ (void)setSelectedAccentID:(NSString *)identifier {
    KyoTokAccentOption *opt = [self accentForID:identifier];
    NSString *normalized = opt.identifier ?: @"silver";
    @synchronized(self) {
        KyoTokCachedAccentID = [normalized copy];
        [NSUserDefaults.standardUserDefaults setObject:normalized forKey:KyoTokAccentIDDefaultsKey];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"accent_color" }];
    });
}

+ (KyoTokAccentOption *)activeAccentOption {
    return [self accentForID:[self selectedAccentID]];
}

+ (NSArray<KyoTokPetOption *> *)allPets {
    static NSArray<KyoTokPetOption *> *pets;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        pets = @[
            [KyoTokPetOption petWithID:@"cat" name:@"Кот" subtitle:@"Рыжий мурлыка"],
            [KyoTokPetOption petWithID:@"fox" name:@"Лис" subtitle:@"Лесной хитрец"],
            [KyoTokPetOption petWithID:@"penguin" name:@"Пингвин" subtitle:@"Северный друг"],
            [KyoTokPetOption petWithID:@"shiba" name:@"Сиба" subtitle:@"Верный пёс"],
            [KyoTokPetOption petWithID:@"boykisser" name:@"Бойкиссер" subtitle:@"Пухлый и милый"],
        ];
    });
    return pets;
}

+ (KyoTokPetOption *)petForID:(NSString *)identifier {
    if (identifier.length > 0) {
        for (KyoTokPetOption *opt in [self allPets]) {
            if ([opt.identifier isEqualToString:identifier]) {
                return opt;
            }
        }
    }
    return [self allPets].firstObject;
}

static NSString *KyoTokCachedPetID = nil;

+ (NSString *)selectedPetID {
    @synchronized(self) {
        if (!KyoTokCachedPetID) {
            NSString *stored = [NSUserDefaults.standardUserDefaults stringForKey:KyoTokPetIDDefaultsKey];
            KyoTokCachedPetID = [self petForID:stored].identifier ?: @"cat";
        }
        return KyoTokCachedPetID;
    }
}

+ (void)setSelectedPetID:(NSString *)identifier {
    KyoTokPetOption *opt = [self petForID:identifier];
    NSString *normalized = opt.identifier ?: @"cat";
    @synchronized(self) {
        KyoTokCachedPetID = [normalized copy];
        [NSUserDefaults.standardUserDefaults setObject:normalized forKey:KyoTokPetIDDefaultsKey];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"pet_id" }];
    });
}

+ (KyoTokPetOption *)activePetOption {
    return [self petForID:[self selectedPetID]];
}

+ (NSArray<KyoTokAvatarShapeOption *> *)allAvatarShapes {
    static NSArray<KyoTokAvatarShapeOption *> *shapes;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shapes = @[
            [KyoTokAvatarShapeOption shapeWithID:@"circle"   name:@"Круг"],
            [KyoTokAvatarShapeOption shapeWithID:@"squircle" name:@"Сквиркл"],
            [KyoTokAvatarShapeOption shapeWithID:@"rounded"  name:@"Квадрат"],
            [KyoTokAvatarShapeOption shapeWithID:@"hexagon"  name:@"Шестиуг."],
            [KyoTokAvatarShapeOption shapeWithID:@"diamond"  name:@"Ромб"],
            [KyoTokAvatarShapeOption shapeWithID:@"heart"    name:@"Сердце"],
            [KyoTokAvatarShapeOption shapeWithID:@"wavy"     name:@"Волна"],
        ];
    });
    return shapes;
}

+ (KyoTokAvatarShapeOption *)avatarShapeForID:(NSString *)identifier {
    if (identifier.length > 0) {
        for (KyoTokAvatarShapeOption *opt in [self allAvatarShapes]) {
            if ([opt.identifier isEqualToString:identifier]) {
                return opt;
            }
        }
    }
    return [self allAvatarShapes].firstObject;
}

static NSString *KyoTokCachedAvatarShapeID = nil;

+ (NSString *)selectedAvatarShapeID {
    @synchronized(self) {
        if (!KyoTokCachedAvatarShapeID) {
            NSString *stored = [NSUserDefaults.standardUserDefaults stringForKey:KyoTokAvatarShapeIDDefaultsKey];
            KyoTokCachedAvatarShapeID = [self avatarShapeForID:stored].identifier ?: @"circle";
        }
        return KyoTokCachedAvatarShapeID;
    }
}

+ (void)setSelectedAvatarShapeID:(NSString *)identifier {
    KyoTokAvatarShapeOption *opt = [self avatarShapeForID:identifier];
    NSString *normalized = opt.identifier ?: @"circle";
    @synchronized(self) {
        KyoTokCachedAvatarShapeID = [normalized copy];
        [NSUserDefaults.standardUserDefaults setObject:normalized forKey:KyoTokAvatarShapeIDDefaultsKey];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"avatar_shape" }];
    });
}

+ (KyoTokAvatarShapeOption *)activeAvatarShapeOption {
    return [self avatarShapeForID:[self selectedAvatarShapeID]];
}

+ (NSArray<KyoTokAppIconOption *> *)allAppIcons {
    static NSArray<KyoTokAppIconOption *> *icons;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        icons = @[
            [KyoTokAppIconOption iconWithID:@"KyoTokIcon_Classic"
                                       name:@"Классик"
                             bundleIconName:nil
                            previewFileName:@"KyoTokIcon_Classic60x60@3x.png"],
            [KyoTokAppIconOption iconWithID:@"KyoTokIcon_OLED"
                                       name:@"OLED"
                             bundleIconName:@"KyoTokIcon_OLED"
                            previewFileName:@"KyoTokIcon_OLED60x60@3x.png"],
            [KyoTokAppIconOption iconWithID:@"KyoTokIcon_Frost"
                                       name:@"Мороз"
                             bundleIconName:@"KyoTokIcon_Frost"
                            previewFileName:@"KyoTokIcon_Frost60x60@3x.png"],
            [KyoTokAppIconOption iconWithID:@"KyoTokIcon_Spring"
                                       name:@"Весна"
                             bundleIconName:@"KyoTokIcon_Spring"
                            previewFileName:@"KyoTokIcon_Spring60x60@3x.png"],
            [KyoTokAppIconOption iconWithID:@"KyoTokIcon_Summer"
                                       name:@"Лето"
                             bundleIconName:@"KyoTokIcon_Summer"
                            previewFileName:@"KyoTokIcon_Summer60x60@3x.png"],
            [KyoTokAppIconOption iconWithID:@"KyoTokIcon_Autumn"
                                       name:@"Осень"
                             bundleIconName:@"KyoTokIcon_Autumn"
                            previewFileName:@"KyoTokIcon_Autumn60x60@3x.png"],
            [KyoTokAppIconOption iconWithID:@"KyoTokIcon_Sunset"
                                       name:@"Закат"
                             bundleIconName:@"KyoTokIcon_Sunset"
                            previewFileName:@"KyoTokIcon_Sunset60x60@3x.png"],
            [KyoTokAppIconOption iconWithID:@"KyoTokIcon_Halloween"
                                       name:@"Хэллоуин"
                             bundleIconName:@"KyoTokIcon_Halloween"
                            previewFileName:@"KyoTokIcon_Halloween60x60@3x.png"],
            [KyoTokAppIconOption iconWithID:@"KyoTokIcon_Christmas"
                                       name:@"Рождество"
                             bundleIconName:@"KyoTokIcon_Christmas"
                            previewFileName:@"KyoTokIcon_Christmas60x60@3x.png"],
            [KyoTokAppIconOption iconWithID:@"KyoTokIcon_TikTok"
                                       name:@"TikTok"
                             bundleIconName:@"KyoTokIcon_TikTok"
                            previewFileName:@"KyoTokIcon_TikTok60x60@3x.png"],
        ];
    });
    return icons;
}

+ (KyoTokAppIconOption *)appIconForID:(NSString *)identifier {
    if (identifier.length > 0) {
        for (KyoTokAppIconOption *opt in [self allAppIcons]) {
            if ([opt.identifier isEqualToString:identifier]) {
                return opt;
            }
        }
    }
    return [self allAppIcons].firstObject;
}

+ (KyoTokAppIconOption *)appIconForBundleName:(NSString *)bundleIconName {
    if (bundleIconName.length > 0) {
        for (KyoTokAppIconOption *opt in [self allAppIcons]) {
            if (opt.bundleIconName && [opt.bundleIconName isEqualToString:bundleIconName]) {
                return opt;
            }
        }
    }
    return [self allAppIcons].firstObject;
}

static NSString *KyoTokCachedAppIconID = nil;

+ (NSString *)selectedAppIconID {
    @synchronized(self) {
        if (!KyoTokCachedAppIconID) {
            NSString *stored = [NSUserDefaults.standardUserDefaults stringForKey:KyoTokAppIconIDDefaultsKey];
            KyoTokCachedAppIconID = [self appIconForID:stored].identifier ?: @"KyoTokIcon_Classic";
        }
        return KyoTokCachedAppIconID;
    }
}

+ (void)setSelectedAppIconID:(NSString *)identifier {
    KyoTokAppIconOption *opt = [self appIconForID:identifier];
    NSString *normalized = opt.identifier ?: @"KyoTokIcon_Classic";
    @synchronized(self) {
        KyoTokCachedAppIconID = [normalized copy];
        [NSUserDefaults.standardUserDefaults setObject:normalized forKey:KyoTokAppIconIDDefaultsKey];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"app_icon" }];
    });
}

+ (KyoTokAppIconOption *)activeAppIconOption {
    return [self appIconForID:[self selectedAppIconID]];
}

+ (NSArray<KyoTokProfileEffectOption *> *)allProfileEffects {
    static NSArray<KyoTokProfileEffectOption *> *effects;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        effects = @[
            [KyoTokProfileEffectOption effectWithID:@"none"      name:@"Нет"       symbol:@"slash.circle"],
            [KyoTokProfileEffectOption effectWithID:@"snow"      name:@"Снег"      symbol:@"snowflake"],
            [KyoTokProfileEffectOption effectWithID:@"leaves"    name:@"Листья"    symbol:@"leaf"],
            [KyoTokProfileEffectOption effectWithID:@"sakura"    name:@"Сакура"    symbol:@"camera.macro"],
            [KyoTokProfileEffectOption effectWithID:@"rain"      name:@"Дождь"     symbol:@"cloud.rain"],
            [KyoTokProfileEffectOption effectWithID:@"fireflies" name:@"Светлячки" symbol:@"sparkle"],
            [KyoTokProfileEffectOption effectWithID:@"sparks"    name:@"Искры"     symbol:@"flame"],
            [KyoTokProfileEffectOption effectWithID:@"matrix"    name:@"Матрица"   symbol:@"chevron.left.forwardslash.chevron.right"],
        ];
    });
    return effects;
}

+ (KyoTokProfileEffectOption *)profileEffectForID:(NSString *)identifier {
    if (identifier.length > 0) {
        for (KyoTokProfileEffectOption *opt in [self allProfileEffects]) {
            if ([opt.identifier isEqualToString:identifier]) {
                return opt;
            }
        }
    }
    return [self allProfileEffects].firstObject;
}

static NSString *KyoTokCachedProfileEffectID = nil;

+ (NSString *)selectedProfileEffectID {
    @synchronized(self) {
        if (!KyoTokCachedProfileEffectID) {
            NSString *stored = [NSUserDefaults.standardUserDefaults stringForKey:KyoTokProfileEffectIDDefaultsKey];
            KyoTokCachedProfileEffectID = [self profileEffectForID:stored].identifier ?: @"none";
        }
        return KyoTokCachedProfileEffectID;
    }
}

+ (void)setSelectedProfileEffectID:(NSString *)identifier {
    KyoTokProfileEffectOption *opt = [self profileEffectForID:identifier];
    NSString *normalized = opt.identifier ?: @"none";
    @synchronized(self) {
        KyoTokCachedProfileEffectID = [normalized copy];
        [NSUserDefaults.standardUserDefaults setObject:normalized forKey:KyoTokProfileEffectIDDefaultsKey];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"profile_effect" }];
    });
}

+ (KyoTokProfileEffectOption *)activeProfileEffectOption {
    return [self profileEffectForID:[self selectedProfileEffectID]];
}

#pragma mark - Nickname gradients & visual streaks

+ (NSArray<KyoTokNickGradientOption *> *)allNickGradients {
    static NSArray<KyoTokNickGradientOption *> *gradients;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        gradients = @[
            [KyoTokNickGradientOption gradientWithID:@"sunset" name:@"Закат"  hexColors:@[ @0xFF6B6B, @0xFFD93D ]],
            [KyoTokNickGradientOption gradientWithID:@"ice"    name:@"Лёд"    hexColors:@[ @0x8EE3FF, @0x5B8CFF ]],
            [KyoTokNickGradientOption gradientWithID:@"aurora" name:@"Аврора" hexColors:@[ @0x38F9D7, @0x667EEA, @0xFF6CAB ]],
            [KyoTokNickGradientOption gradientWithID:@"sakura" name:@"Сакура" hexColors:@[ @0xFFC2DC, @0xFF5FA2 ]],
            [KyoTokNickGradientOption gradientWithID:@"fire"   name:@"Огонь"  hexColors:@[ @0xFF416C, @0xFF9F1C ]],
            [KyoTokNickGradientOption gradientWithID:@"mint"   name:@"Мята"   hexColors:@[ @0x43E97B, @0x38F9D7 ]],
            [KyoTokNickGradientOption gradientWithID:@"cyber"  name:@"Кибер"  hexColors:@[ @0x00F2FE, @0x9B51E0 ]],
            [KyoTokNickGradientOption gradientWithID:@"gold"   name:@"Золото" hexColors:@[ @0xFFE680, @0xF59E0B ]],
        ];
    });
    return gradients;
}

+ (KyoTokNickGradientOption *)nickGradientForID:(NSString *)identifier {
    if ([identifier isEqualToString:@"custom"]) {
        @synchronized(self) {
            if (!KyoTokCachedCustomNickOption) {
                NSMutableArray<NSNumber *> *values = [NSMutableArray arrayWithCapacity:3];
                for (NSString *color in [self customNickGradientHexColors]) {
                    unsigned int value = 0;
                    [[NSScanner scannerWithString:[color substringFromIndex:1]] scanHexInt:&value];
                    [values addObject:@(value)];
                }
                KyoTokCachedCustomNickOption = [KyoTokNickGradientOption gradientWithID:@"custom" name:@"Свои цвета" hexColors:values];
            }
            return KyoTokCachedCustomNickOption;
        }
    }
    if (identifier.length > 0) {
        for (KyoTokNickGradientOption *opt in [self allNickGradients]) {
            if ([opt.identifier isEqualToString:identifier]) {
                return opt;
            }
        }
    }
    return [self allNickGradients].firstObject;
}

static NSArray<NSString *> *KyoTokNormalizedNickColors(id input) {
    if (![input isKindOfClass:NSArray.class] || [input count] < 2 || [input count] > 3) return nil;
    NSCharacterSet *invalid = [NSCharacterSet characterSetWithCharactersInString:@"0123456789ABCDEFabcdef"].invertedSet;
    NSMutableArray *colors = [NSMutableArray arrayWithCapacity:[input count]];
    for (id value in input) {
        if (![value isKindOfClass:NSString.class] || [value length] > 32) return nil;
        NSString *color = [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if ([color hasPrefix:@"#"]) color = [color substringFromIndex:1];
        if (color.length != 6 || [color rangeOfCharacterFromSet:invalid].location != NSNotFound) return nil;
        [colors addObject:[@"#" stringByAppendingString:color.uppercaseString]];
    }
    return [colors copy];
}

+ (NSArray<NSString *> *)customNickGradientHexColors {
    return KyoTokNormalizedNickColors([NSUserDefaults.standardUserDefaults arrayForKey:KyoTokCustomNickColorsDefaultsKey])
        ?: @[ @"#8EE3FF", @"#FF6CAB" ];
}

+ (BOOL)setCustomNickGradientHexColors:(NSArray<NSString *> *)colors {
    NSArray *normalized = KyoTokNormalizedNickColors(colors);
    if (!normalized) return NO;
    @synchronized(self) {
        [NSUserDefaults.standardUserDefaults setObject:normalized forKey:KyoTokCustomNickColorsDefaultsKey];
        KyoTokCachedCustomNickOption = nil;
        [self setSelectedNickGradientID:@"custom"];
    }
    return YES;
}

static NSString *KyoTokCachedNickGradientID = nil;
static NSString *KyoTokCachedNickGradientScope = nil;
static NSInteger KyoTokCachedVisualStreakDays = 0;
static NSString *KyoTokCachedVisualStreakMode = nil;

+ (NSString *)selectedNickGradientID {
    @synchronized(self) {
        if (!KyoTokCachedNickGradientID) {
            NSString *stored = [NSUserDefaults.standardUserDefaults stringForKey:KyoTokNickGradientIDDefaultsKey];
            KyoTokCachedNickGradientID = [self nickGradientForID:stored].identifier ?: @"sunset";
        }
        return KyoTokCachedNickGradientID;
    }
}

+ (void)setSelectedNickGradientID:(NSString *)identifier {
    KyoTokNickGradientOption *opt = [self nickGradientForID:identifier];
    NSString *normalized = opt.identifier ?: @"sunset";
    @synchronized(self) {
        KyoTokCachedNickGradientID = [normalized copy];
        [NSUserDefaults.standardUserDefaults setObject:normalized forKey:KyoTokNickGradientIDDefaultsKey];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"nick_gradient_preset" }];
    });
}

+ (KyoTokNickGradientOption *)activeNickGradientOption {
    return [self nickGradientForID:[self selectedNickGradientID]];
}

+ (NSString *)nickGradientScope {
    @synchronized(self) {
        if (!KyoTokCachedNickGradientScope) {
            NSString *stored = [NSUserDefaults.standardUserDefaults stringForKey:KyoTokNickGradientScopeDefaultsKey];
            KyoTokCachedNickGradientScope = [stored isEqualToString:@"mine"] ? @"mine" : @"all";
        }
        return KyoTokCachedNickGradientScope;
    }
}

+ (void)setNickGradientScope:(NSString *)scope {
    NSString *normalized = [scope isEqualToString:@"mine"] ? @"mine" : @"all";
    @synchronized(self) {
        KyoTokCachedNickGradientScope = normalized;
        [NSUserDefaults.standardUserDefaults setObject:normalized forKey:KyoTokNickGradientScopeDefaultsKey];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"nick_gradient_scope" }];
    });
}

+ (NSInteger)visualStreakDays {
    @synchronized(self) {
        if (KyoTokCachedVisualStreakDays <= 0) {
            NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
            if ([defaults objectForKey:KyoTokVisualStreakDaysDefaultsKey] == nil) {
                KyoTokCachedVisualStreakDays = 100;
            } else {
                NSInteger stored = [defaults integerForKey:KyoTokVisualStreakDaysDefaultsKey];
                KyoTokCachedVisualStreakDays = MAX(1, MIN(99999, stored));
            }
        }
        return KyoTokCachedVisualStreakDays;
    }
}

+ (void)setVisualStreakDays:(NSInteger)days {
    NSInteger clamped = MAX(1, MIN(99999, days));
    @synchronized(self) {
        KyoTokCachedVisualStreakDays = clamped;
        [NSUserDefaults.standardUserDefaults setInteger:clamped forKey:KyoTokVisualStreakDaysDefaultsKey];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"visual_streak_days" }];
    });
}

+ (NSString *)visualStreakMode {
    @synchronized(self) {
        if (!KyoTokCachedVisualStreakMode) {
            NSString *stored = [NSUserDefaults.standardUserDefaults stringForKey:KyoTokVisualStreakModeDefaultsKey];
            KyoTokCachedVisualStreakMode = [stored isEqualToString:@"existing"] ? @"existing" : @"all";
        }
        return KyoTokCachedVisualStreakMode;
    }
}

+ (void)setVisualStreakMode:(NSString *)mode {
    NSString *normalized = [mode isEqualToString:@"existing"] ? @"existing" : @"all";
    @synchronized(self) {
        KyoTokCachedVisualStreakMode = normalized;
        [NSUserDefaults.standardUserDefaults setObject:normalized forKey:KyoTokVisualStreakModeDefaultsKey];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"visual_streak_mode" }];
    });
}

#pragma mark - Auto-streak renewal settings

static void KyoTokPostStreakPayloadChange(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"streak_payload" }];
    });
}

static NSString *KyoTokTodayDateKey(void) {
    static NSDateFormatter *fmt;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        fmt = [NSDateFormatter new];
        fmt.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        fmt.dateFormat = @"yyyy-MM-dd";
    });
    @synchronized(fmt) {
        fmt.timeZone = [NSTimeZone localTimeZone];
        return [fmt stringFromDate:[NSDate date]];
    }
}

+ (NSString *)streakMode {
    NSString *val = [NSUserDefaults.standardUserDefaults stringForKey:KyoTokStreakModeDefaultsKey];
    return [val isEqualToString:@"sticker"] ? @"sticker" : @"emoji";
}

+ (void)setStreakMode:(NSString *)mode {
    NSString *normalized = [mode isEqualToString:@"sticker"] ? @"sticker" : @"emoji";
    [NSUserDefaults.standardUserDefaults setObject:normalized forKey:KyoTokStreakModeDefaultsKey];
    KyoTokPostStreakPayloadChange();
}

+ (NSString *)streakEmoji {
    NSString *val = [NSUserDefaults.standardUserDefaults stringForKey:KyoTokStreakEmojiDefaultsKey];
    NSString *trimmed = [val stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    return trimmed.length > 0 ? trimmed : @"🔥";
}

+ (void)setStreakEmoji:(NSString *)emoji {
    NSString *trimmed = [emoji stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *normalized = trimmed.length > 0 ? trimmed : @"🔥";
    if (normalized.length > 64) {
        normalized = [normalized substringToIndex:64];
    }
    [NSUserDefaults.standardUserDefaults setObject:normalized forKey:KyoTokStreakEmojiDefaultsKey];
    KyoTokPostStreakPayloadChange();
}

+ (NSString *)streakStickerID {
    return [NSUserDefaults.standardUserDefaults stringForKey:KyoTokStreakStickerIDDefaultsKey] ?: @"";
}

+ (void)setStreakStickerID:(NSString *)stickerID {
    if (stickerID.length > 0) {
        [NSUserDefaults.standardUserDefaults setObject:stickerID forKey:KyoTokStreakStickerIDDefaultsKey];
    } else {
        [NSUserDefaults.standardUserDefaults removeObjectForKey:KyoTokStreakStickerIDDefaultsKey];
    }
    KyoTokPostStreakPayloadChange();
}

+ (NSString *)streakStickerName {
    return [NSUserDefaults.standardUserDefaults stringForKey:KyoTokStreakStickerNameDefaultsKey] ?: @"";
}

+ (void)setStreakStickerName:(NSString *)name {
    if (name.length > 0) {
        [NSUserDefaults.standardUserDefaults setObject:name forKey:KyoTokStreakStickerNameDefaultsKey];
    } else {
        [NSUserDefaults.standardUserDefaults removeObjectForKey:KyoTokStreakStickerNameDefaultsKey];
    }
}

+ (NSString *)streakStickerURL {
    return [NSUserDefaults.standardUserDefaults stringForKey:KyoTokStreakStickerURLDefaultsKey] ?: @"";
}

+ (void)setStreakStickerURL:(NSString *)urlString {
    if (urlString.length > 0) {
        [NSUserDefaults.standardUserDefaults setObject:urlString forKey:KyoTokStreakStickerURLDefaultsKey];
    } else {
        [NSUserDefaults.standardUserDefaults removeObjectForKey:KyoTokStreakStickerURLDefaultsKey];
    }
}

+ (NSString *)streakSummary {
    if ([[self streakMode] isEqualToString:@"sticker"] && [self streakStickerID].length > 0) {
        NSString *name = [self streakStickerName];
        return name.length > 0 ? name : KyoTokL(@"Стикер", @"Sticker");
    }
    NSString *emoji = [self streakEmoji];
    if ([emoji isEqualToString:@"🔥"]) {
        return KyoTokL(@"🔥 Огонь", @"🔥 Fire");
    }
    return emoji;
}

+ (BOOL)hasSentStreakTodayForConversationID:(NSString *)conversationID {
    if (!conversationID.length) return YES;
    NSString *today = KyoTokTodayDateKey();
    @synchronized(self) {
        NSDictionary *dict = [NSUserDefaults.standardUserDefaults dictionaryForKey:KyoTokStreakSentDatesDefaultsKey];
        NSString *stored = [dict isKindOfClass:[NSDictionary class]] ? dict[conversationID] : nil;
        return [stored isKindOfClass:[NSString class]] && [stored isEqualToString:today];
    }
}

+ (void)markStreakSentForConversationID:(NSString *)conversationID {
    if (!conversationID.length) return;
    NSString *today = KyoTokTodayDateKey();
    @synchronized(self) {
        NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
        NSDictionary *existing = [defaults dictionaryForKey:KyoTokStreakSentDatesDefaultsKey];
        NSMutableDictionary<NSString *, NSString *> *updated = [NSMutableDictionary dictionary];
        if ([existing isKindOfClass:[NSDictionary class]]) {
            [existing enumerateKeysAndObjectsUsingBlock:^(id key, id obj, BOOL *stop) {
                if ([key isKindOfClass:[NSString class]] &&
                    [obj isKindOfClass:[NSString class]] &&
                    [(NSString *)obj isEqualToString:today]) {
                    updated[key] = obj;
                }
            }];
        }
        updated[conversationID] = today;
        [defaults setObject:[updated copy] forKey:KyoTokStreakSentDatesDefaultsKey];
    }
}

+ (NSUInteger)streakSentTodayCount {
    NSString *today = KyoTokTodayDateKey();
    __block NSUInteger count = 0;
    @synchronized(self) {
        NSDictionary *dict = [NSUserDefaults.standardUserDefaults dictionaryForKey:KyoTokStreakSentDatesDefaultsKey];
        if ([dict isKindOfClass:[NSDictionary class]]) {
            [dict enumerateKeysAndObjectsUsingBlock:^(id key, id obj, BOOL *stop) {
                if ([obj isKindOfClass:[NSString class]] && [(NSString *)obj isEqualToString:today]) {
                    count++;
                }
            }];
        }
    }
    return count;
}

+ (void)clearStreakSentHistory {
    @synchronized(self) {
        [NSUserDefaults.standardUserDefaults removeObjectForKey:KyoTokStreakSentDatesDefaultsKey];
    }
}

+ (BOOL)hasSavedPetPosition {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    return [defaults objectForKey:KyoTokPetPosXDefaultsKey] != nil &&
           [defaults objectForKey:KyoTokPetPosYDefaultsKey] != nil;
}

+ (void)getSavedPetPositionX:(double *)outX y:(double *)outY {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if (outX) *outX = [defaults doubleForKey:KyoTokPetPosXDefaultsKey];
    if (outY) *outY = [defaults doubleForKey:KyoTokPetPosYDefaultsKey];
}

+ (void)setSavedPetPositionX:(double)xFrac y:(double)yFrac {
    double cx = fmin(fmax(xFrac, 0.0), 1.0);
    double cy = fmin(fmax(yFrac, 0.0), 1.0);
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    [defaults setDouble:cx forKey:KyoTokPetPosXDefaultsKey];
    [defaults setDouble:cy forKey:KyoTokPetPosYDefaultsKey];
}

+ (void)postPetEvent:(NSString *)event {
    if (!event.length) return;
    if (![self boolForKey:@"pet_enabled"]) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokPetEventNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokPetEventKey: event }];
    });
}

+ (NSMutableDictionary<NSString *, NSNumber *> *)valuesCache {
    static NSMutableDictionary<NSString *, NSNumber *> *cache;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cache = [NSMutableDictionary dictionary];
        NSDictionary *stored = [NSUserDefaults.standardUserDefaults dictionaryForKey:KyoTokValuesDefaultsKey];
        if ([stored isKindOfClass:[NSDictionary class]]) {
            [stored enumerateKeysAndObjectsUsingBlock:^(id key, id obj, BOOL *stop) {
                if ([key isKindOfClass:[NSString class]] && [obj isKindOfClass:[NSNumber class]]) {
                    cache[key] = obj;
                }
            }];
        }
    });
    return cache;
}

+ (NSArray<KyoTokSettingItem *> *)liquidSuiteItems {
    return [self itemsForSectionID:@"liquid_suite"];
}

+ (BOOL)isLiquidSuiteEnabledForKey:(NSString *)subKey {
    if (!subKey.length) return NO;
    if ([subKey isEqualToString:@"lg_reposts"]) {
        return YES;
    }
    if ([subKey isEqualToString:@"lg_side_drawer"]) {
        return [self boolForKey:@"lg_side_drawer"];
    }
    if ([subKey isEqualToString:@"lg_panels"]) {
        return [self boolForKey:@"exp_glass_panels"] ||
               ([self boolForKey:@"lg_tiktok_master"] && [self boolForKey:@"lg_panels"]);
    }
    return [self boolForKey:@"lg_tiktok_master"] && [self boolForKey:subKey];
}

+ (BOOL)isLiquidSuiteExpanded {
    return [NSUserDefaults.standardUserDefaults boolForKey:KyoTokLiquidSuiteExpandedKey];
}

+ (void)setLiquidSuiteExpanded:(BOOL)expanded {
    [NSUserDefaults.standardUserDefaults setBool:expanded forKey:KyoTokLiquidSuiteExpandedKey];
}

+ (BOOL)boolForKey:(NSString *)identifier {
    if (!identifier.length) return NO;
    @synchronized(self) {
        NSNumber *val = [self valuesCache][identifier];
        if (val != nil) {
            return val.boolValue;
        }
    }
    KyoTokSettingItem *item = [self itemForID:identifier];
    return item ? item.defaultValue : NO;
}

+ (void)setBool:(BOOL)value forKey:(NSString *)identifier {
    if (!identifier.length) return;
    @synchronized(self) {
        NSMutableDictionary<NSString *, NSNumber *> *cache = [self valuesCache];
        cache[identifier] = @(value);
        // Keep floating Liquid Glass and full-bar matte blur mutually exclusive.
        if (value && [identifier isEqualToString:@"liquid_glass_tabbar"]) {
            cache[@"tabbar_matte_blur"] = @NO;
        } else if (value && [identifier isEqualToString:@"tabbar_matte_blur"]) {
            cache[@"liquid_glass_tabbar"] = @NO;
        }
        [NSUserDefaults.standardUserDefaults setObject:[cache copy] forKey:KyoTokValuesDefaultsKey];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: identifier }];
    });
}

#pragma mark - Tab bar Liquid Glass settings

static void KyoTokPostSettingChange(NSString *key) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: key }];
    });
}

+ (NSString *)tabGlassStyle {
    NSString *val = [NSUserDefaults.standardUserDefaults stringForKey:KyoTokTabGlassStyleKey];
    return [val isEqualToString:@"clear"] ? @"clear" : @"regular";
}

+ (void)setTabGlassStyle:(NSString *)style {
    NSString *normalized = [style isEqualToString:@"clear"] ? @"clear" : @"regular";
    [NSUserDefaults.standardUserDefaults setObject:normalized forKey:KyoTokTabGlassStyleKey];
    KyoTokPostSettingChange(@"tabGlass_style");
}

+ (NSString *)tabGlassTheme {
    NSString *val = [NSUserDefaults.standardUserDefaults stringForKey:KyoTokTabGlassThemeKey];
    if ([val isEqualToString:@"dark"] || [val isEqualToString:@"light"]) return val;
    return @"auto";
}

+ (void)setTabGlassTheme:(NSString *)theme {
    NSString *normalized = ([theme isEqualToString:@"dark"] || [theme isEqualToString:@"light"]) ? theme : @"auto";
    [NSUserDefaults.standardUserDefaults setObject:normalized forKey:KyoTokTabGlassThemeKey];
    KyoTokPostSettingChange(@"tabGlass_theme");
}

+ (NSString *)tabGlassTintID {
    NSString *val = [NSUserDefaults.standardUserDefaults stringForKey:KyoTokTabGlassTintIDKey];
    if (!val.length) return @"silver";
    if ([val isEqualToString:@"none"]) return @"none";
    for (KyoTokAccentOption *opt in [self allAccents]) {
        if ([opt.identifier isEqualToString:val]) return val;
    }
    return @"silver";
}

+ (void)setTabGlassTintID:(NSString *)tintID {
    NSString *normalized = @"none";
    if (tintID.length && ![tintID isEqualToString:@"none"]) {
        for (KyoTokAccentOption *opt in [self allAccents]) {
            if ([opt.identifier isEqualToString:tintID]) {
                normalized = opt.identifier;
                break;
            }
        }
    }
    [NSUserDefaults.standardUserDefaults setObject:normalized forKey:KyoTokTabGlassTintIDKey];
    KyoTokPostSettingChange(@"tabGlass_tint");
}

+ (double)tabGlassTintAlpha {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if ([defaults objectForKey:KyoTokTabGlassTintAlphaKey] == nil) return 0.14;
    double val = [defaults doubleForKey:KyoTokTabGlassTintAlphaKey];
    return fmin(fmax(val, 0.0), 0.45);
}

+ (void)setTabGlassTintAlpha:(double)alpha {
    double clamped = fmin(fmax(alpha, 0.0), 0.45);
    [NSUserDefaults.standardUserDefaults setDouble:clamped forKey:KyoTokTabGlassTintAlphaKey];
    KyoTokPostSettingChange(@"tabGlass_tintAlpha");
}

+ (double)tabGlassRadius {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if ([defaults objectForKey:KyoTokTabGlassRadiusKey] == nil) return 0.0;
    double val = [defaults doubleForKey:KyoTokTabGlassRadiusKey];
    if (val <= 0.5) return 0.0;
    return fmin(fmax(val, 16.0), 34.0);
}

+ (void)setTabGlassRadius:(double)radius {
    double normalized = (radius <= 0.5) ? 0.0 : fmin(fmax(radius, 16.0), 34.0);
    [NSUserDefaults.standardUserDefaults setDouble:normalized forKey:KyoTokTabGlassRadiusKey];
    KyoTokPostSettingChange(@"tabGlass_radius");
}

+ (BOOL)tabGlassShadowEnabled {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if ([defaults objectForKey:KyoTokTabGlassShadowKey] == nil) return YES;
    return [defaults boolForKey:KyoTokTabGlassShadowKey];
}

+ (void)setTabGlassShadowEnabled:(BOOL)enabled {
    [NSUserDefaults.standardUserDefaults setBool:enabled forKey:KyoTokTabGlassShadowKey];
    KyoTokPostSettingChange(@"tabGlass_shadow");
}

+ (BOOL)tabGlassPillEnabled {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if ([defaults objectForKey:KyoTokTabGlassPillKey] == nil) return YES;
    return [defaults boolForKey:KyoTokTabGlassPillKey];
}

+ (void)setTabGlassPillEnabled:(BOOL)enabled {
    [NSUserDefaults.standardUserDefaults setBool:enabled forKey:KyoTokTabGlassPillKey];
    KyoTokPostSettingChange(@"tabGlass_pill");
}

+ (double)tabGlassPillAlpha {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if ([defaults objectForKey:KyoTokTabGlassPillAlphaKey] == nil) return 0.20;
    double val = [defaults doubleForKey:KyoTokTabGlassPillAlphaKey];
    return fmin(fmax(val, 0.08), 0.45);
}

+ (void)setTabGlassPillAlpha:(double)alpha {
    double clamped = fmin(fmax(alpha, 0.08), 0.45);
    [NSUserDefaults.standardUserDefaults setDouble:clamped forKey:KyoTokTabGlassPillAlphaKey];
    KyoTokPostSettingChange(@"tabGlass_pillAlpha");
}

+ (BOOL)tabGlassAutoFit {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if ([defaults objectForKey:KyoTokTabGlassAutoFitKey] == nil) return YES;
    return [defaults boolForKey:KyoTokTabGlassAutoFitKey];
}

+ (void)setTabGlassAutoFit:(BOOL)autoFit {
    [NSUserDefaults.standardUserDefaults setBool:autoFit forKey:KyoTokTabGlassAutoFitKey];
    KyoTokPostSettingChange(@"tabGlass_autoFit");
}

+ (BOOL)isTabGlassCustomized {
    return ![[self tabGlassStyle] isEqualToString:@"regular"] ||
           ![[self tabGlassTheme] isEqualToString:@"auto"] ||
           ![[self tabGlassTintID] isEqualToString:@"silver"] ||
           fabs([self tabGlassTintAlpha] - 0.14) > 0.01 ||
           [self tabGlassRadius] > 0.5 ||
           ![self tabGlassShadowEnabled] ||
           ![self tabGlassPillEnabled] ||
           fabs([self tabGlassPillAlpha] - 0.20) > 0.01 ||
           ![self tabGlassAutoFit];
}

+ (void)resetTabGlassSettings {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    [defaults removeObjectForKey:KyoTokTabGlassStyleKey];
    [defaults removeObjectForKey:KyoTokTabGlassThemeKey];
    [defaults removeObjectForKey:KyoTokTabGlassTintIDKey];
    [defaults removeObjectForKey:KyoTokTabGlassTintAlphaKey];
    [defaults removeObjectForKey:KyoTokTabGlassRadiusKey];
    [defaults removeObjectForKey:KyoTokTabGlassShadowKey];
    [defaults removeObjectForKey:KyoTokTabGlassPillKey];
    [defaults removeObjectForKey:KyoTokTabGlassPillAlphaKey];
    [defaults removeObjectForKey:KyoTokTabGlassAutoFitKey];
    KyoTokPostSettingChange(@"tabGlass_reset");
}

+ (NSString *)tabGlassSummary {
    NSString *styleName = [[self tabGlassStyle] isEqualToString:@"clear"] ? @"Clear" : @"Tinted";
    if ([self tabGlassPillEnabled]) {
        return [NSString stringWithFormat:@"%@ · %@", styleName, KyoTokL(@"Пилюля", @"Pill")];
    }
    return styleName;
}

+ (double)savedPlaybackRate {
    double rate = [NSUserDefaults.standardUserDefaults doubleForKey:KyoTokSavedSpeedDefaultsKey];
    return (rate >= 0.5 && rate <= 3.0) ? rate : 1.0;
}

+ (void)setSavedPlaybackRate:(double)rate {
    if (rate >= 0.5 && rate <= 3.0) {
        [NSUserDefaults.standardUserDefaults setDouble:rate forKey:KyoTokSavedSpeedDefaultsKey];
        dispatch_async(dispatch_get_main_queue(), ^{
            [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                              object:nil
                                                            userInfo:@{ KyoTokChangedSettingKey: @"playback_rate" }];
        });
    }
}

static double KyoTokCachedHoldSpeed = 0.0;
static NSString *KyoTokCachedFeedStopWords = nil;
static NSArray<NSString *> *KyoTokCachedFeedStopWordTokens = nil;
static NSInteger KyoTokCachedFeedMaxDuration = -1;

+ (double)holdPlaybackRate {
    @synchronized(self) {
        if (KyoTokCachedHoldSpeed < 1.2) {
            double stored = [NSUserDefaults.standardUserDefaults doubleForKey:KyoTokHoldSpeedDefaultsKey];
            KyoTokCachedHoldSpeed = (stored >= 1.5 && stored <= 3.0) ? stored : 2.0;
        }
        return KyoTokCachedHoldSpeed;
    }
}

+ (void)setHoldPlaybackRate:(double)rate {
    double clamped = (rate >= 1.5 && rate <= 3.0) ? rate : 2.0;
    @synchronized(self) {
        KyoTokCachedHoldSpeed = clamped;
        [NSUserDefaults.standardUserDefaults setDouble:clamped forKey:KyoTokHoldSpeedDefaultsKey];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"hold_speed_rate" }];
    });
}

static NSArray<NSString *> *KyoTokParseStopWordTokens(NSString *raw) {
    if (![raw isKindOfClass:[NSString class]] || raw.length == 0) return @[];
    NSCharacterSet *seps = [NSCharacterSet characterSetWithCharactersInString:@",;\n\r"];
    NSArray<NSString *> *parts = [raw componentsSeparatedByCharactersInSet:seps];
    NSMutableArray<NSString *> *tokens = [NSMutableArray array];
    for (NSString *part in parts) {
        NSString *t = [[part stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] lowercaseString];
        if (t.length > 0 && ![tokens containsObject:t]) {
            [tokens addObject:t];
        }
    }
    return [tokens copy];
}

+ (NSString *)feedStopWords {
    @synchronized(self) {
        if (!KyoTokCachedFeedStopWords) {
            NSString *stored = [NSUserDefaults.standardUserDefaults stringForKey:KyoTokFeedStopWordsDefaultsKey];
            KyoTokCachedFeedStopWords = stored ? [stored copy] : @"";
            KyoTokCachedFeedStopWordTokens = KyoTokParseStopWordTokens(KyoTokCachedFeedStopWords);
        }
        return KyoTokCachedFeedStopWords;
    }
}

+ (void)setFeedStopWords:(NSString *)rawWords {
    NSString *normalized = [rawWords isKindOfClass:[NSString class]]
        ? [rawWords stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
        : @"";
    @synchronized(self) {
        KyoTokCachedFeedStopWords = [normalized copy];
        KyoTokCachedFeedStopWordTokens = KyoTokParseStopWordTokens(normalized);
        if (normalized.length > 0) {
            [NSUserDefaults.standardUserDefaults setObject:normalized forKey:KyoTokFeedStopWordsDefaultsKey];
        } else {
            [NSUserDefaults.standardUserDefaults removeObjectForKey:KyoTokFeedStopWordsDefaultsKey];
        }
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"feed_filters" }];
    });
}

+ (NSArray<NSString *> *)feedStopWordTokens {
    @synchronized(self) {
        if (!KyoTokCachedFeedStopWordTokens) {
            [self feedStopWords];
        }
        return KyoTokCachedFeedStopWordTokens ?: @[];
    }
}

+ (NSInteger)feedMaxDurationSec {
    @synchronized(self) {
        if (KyoTokCachedFeedMaxDuration < 0) {
            NSInteger stored = [NSUserDefaults.standardUserDefaults integerForKey:KyoTokFeedMaxDurationDefaultsKey];
            KyoTokCachedFeedMaxDuration = MAX(0, MIN(3600, stored));
        }
        return KyoTokCachedFeedMaxDuration;
    }
}

+ (void)setFeedMaxDurationSec:(NSInteger)seconds {
    NSInteger clamped = MAX(0, MIN(3600, seconds));
    @synchronized(self) {
        KyoTokCachedFeedMaxDuration = clamped;
        [NSUserDefaults.standardUserDefaults setInteger:clamped forKey:KyoTokFeedMaxDurationDefaultsKey];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"feed_filters" }];
    });
}

+ (NSString *)feedFiltersSummary {
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    NSUInteger words = [self feedStopWordTokens].count;
    if (words > 0) {
        [parts addObject:[NSString stringWithFormat:KyoTokL(@"%lu слов", @"%lu words"), (unsigned long)words]];
    }
    NSInteger maxDur = [self feedMaxDurationSec];
    if (maxDur > 0) {
        [parts addObject:[NSString stringWithFormat:KyoTokL(@"до %ld с", @"up to %ld s"), (long)maxDur]];
    }
    if ([self boolForKey:@"hide_slideshows"]) {
        [parts addObject:KyoTokL(@"без фото", @"no photos")];
    }
    return parts.count > 0 ? [parts componentsJoinedByString:@" · "] : KyoTokL(@"Не заданы", @"None");
}

+ (NSArray<NSString *> *)quickSettingIDs {
    NSArray *stored = [NSUserDefaults.standardUserDefaults arrayForKey:KyoTokQuickIDsDefaultsKey];
    NSMutableArray<NSString *> *result = [NSMutableArray array];
    if ([stored isKindOfClass:[NSArray class]]) {
        for (id raw in stored) {
            if (result.count >= KyoTokMaxQuickSettings) break;
            if ([raw isKindOfClass:[NSString class]] &&
                [self itemForID:raw] &&
                ![result containsObject:raw]) {
                [result addObject:raw];
            }
        }
    }
    return [result copy];
}

+ (void)setQuickSettingIDs:(NSArray<NSString *> *)identifiers {
    NSMutableArray<NSString *> *sanitized = [NSMutableArray array];
    for (id raw in identifiers) {
        if (sanitized.count >= KyoTokMaxQuickSettings) break;
        if ([raw isKindOfClass:[NSString class]] &&
            [self itemForID:raw] &&
            ![sanitized containsObject:raw]) {
            [sanitized addObject:raw];
        }
    }
    [NSUserDefaults.standardUserDefaults setObject:sanitized forKey:KyoTokQuickIDsDefaultsKey];
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"quick_ids" }];
    });
}

+ (NSString *)languageOverride {
    return KyoTokSupportedLanguageCode([NSUserDefaults.standardUserDefaults stringForKey:KyoTokLanguageDefaultsKey]);
}

+ (NSString *)languageCode {
    return [self languageOverride] ?: KyoTokDetectedLanguageCode();
}

+ (void)setLanguageCode:(NSString *)code {
    NSString *normalized = KyoTokSupportedLanguageCode(code);
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if (normalized) [defaults setObject:normalized forKey:KyoTokLanguageDefaultsKey];
    else [defaults removeObjectForKey:KyoTokLanguageDefaultsKey];
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"language" }];
    });
}

+ (BOOL)isRussianLanguage {
    return [[self languageCode] isEqualToString:@"ru"];
}

+ (NSInteger)screenTimeLimitMinutes {
    NSInteger minutes = [NSUserDefaults.standardUserDefaults integerForKey:KyoTokScreenTimeLimitDefaultsKey];
    return MIN(1440, MAX(0, minutes));
}

+ (void)setScreenTimeLimitMinutes:(NSInteger)minutes {
    [NSUserDefaults.standardUserDefaults setInteger:MIN(1440, MAX(0, minutes)) forKey:KyoTokScreenTimeLimitDefaultsKey];
    KyoTokPostSettingChange(@"screen_time_limit");
}

+ (BOOL)hasCompletedOnboarding {
    return [NSUserDefaults.standardUserDefaults boolForKey:KyoTokOnboardingCompletedKey];
}

+ (void)setHasCompletedOnboarding:(BOOL)completed {
    [NSUserDefaults.standardUserDefaults setBool:completed forKey:KyoTokOnboardingCompletedKey];
}

+ (NSString *)modVersion {
    return @"v1.1";
}

+ (NSString *)tiktokVersion {
    static NSString *cached;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSDictionary *info = NSBundle.mainBundle.infoDictionary;
        NSString *shortVer = [info[@"CFBundleShortVersionString"] isKindOfClass:[NSString class]]
            ? info[@"CFBundleShortVersionString"] : nil;
        NSString *buildVer = [info[@"CFBundleVersion"] isKindOfClass:[NSString class]]
            ? info[@"CFBundleVersion"] : nil;
        if (shortVer.length > 0) {
            cached = [shortVer copy];
        } else if (buildVer.length > 0) {
            cached = [buildVer copy];
        } else {
            cached = @"?";
        }
    });
    return cached;
}

static void KyoTokInvalidateSettingsCaches(void) {
    KyoTokCachedRegionCode = nil;
    KyoTokCachedAccentID = nil;
    KyoTokCachedPetID = nil;
    KyoTokCachedAvatarShapeID = nil;
    KyoTokCachedAppIconID = nil;
    KyoTokCachedProfileEffectID = nil;
    KyoTokCachedNickGradientID = nil;
    KyoTokCachedNickGradientScope = nil;
    KyoTokCachedCustomNickOption = nil;
    KyoTokCachedVisualStreakDays = 0;
    KyoTokCachedVisualStreakMode = nil;
    KyoTokCachedHoldSpeed = 0;
    KyoTokCachedFeedStopWords = nil;
    KyoTokCachedFeedStopWordTokens = nil;
    KyoTokCachedFeedMaxDuration = -1;
}

#pragma mark - Settings backup

const NSUInteger KyoTokSettingsBackupMaxBytes = 128 * 1024;

// This toggle lives in the feed filters card outside the quick-settings catalog.
static NSString *const KyoTokHideSlideshowsBackupKey = @"hide_slideshows";

typedef id (^KyoTokBackupValidator)(id value);

static BOOL KyoTokBackupBoolean(id value) {
    return [value isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID();
}

static KyoTokBackupValidator KyoTokBackupChoice(NSArray<NSString *> *choices) {
    return ^id(id value) {
        return [value isKindOfClass:NSString.class] && [choices containsObject:value] ? value : nil;
    };
}

static KyoTokBackupValidator KyoTokBackupNumber(double min, double max, BOOL integer) {
    return ^id(id value) {
        if (![value isKindOfClass:NSNumber.class] || KyoTokBackupBoolean(value)) return nil;
        double number = [value doubleValue];
        return isfinite(number) && number >= min && number <= max && (!integer || trunc(number) == number) ? value : nil;
    };
}

static KyoTokBackupValidator KyoTokBackupText(NSUInteger limit) {
    return ^id(id value) { return [value isKindOfClass:NSString.class] && [value length] <= limit ? value : nil; };
}

static NSDictionary<NSString *, KyoTokBackupValidator> *KyoTokBackupRules(void) {
    static NSDictionary *rules;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        id flag = ^id(id value) { return KyoTokBackupBoolean(value) ? value : nil; };
        NSArray *accents = [[KyoTokSettings allAccents] valueForKey:@"identifier"];
        NSArray *gradients = [[KyoTokSettings allNickGradients] valueForKey:@"identifier"];
        rules = @{
            KyoTokValuesDefaultsKey: ^id(id value) {
                if (![value isKindOfClass:NSDictionary.class]) return nil;
                for (id key in value) {
                    if (![key isKindOfClass:NSString.class] || !KyoTokBackupBoolean(value[key])) return nil;
                    if (![KyoTokSettings itemForID:key] && ![key isEqualToString:KyoTokHideSlideshowsBackupKey]) return nil;
                }
                if ([value[@"liquid_glass_tabbar"] boolValue] && [value[@"tabbar_matte_blur"] boolValue]) return nil;
                return value;
            },
            KyoTokQuickIDsDefaultsKey: ^id(id value) {
                if (![value isKindOfClass:NSArray.class] || [value count] > KyoTokMaxQuickSettings) return nil;
                NSMutableSet *seen = [NSMutableSet set];
                for (id key in value) {
                    if (![key isKindOfClass:NSString.class] || ![KyoTokSettings itemForID:key] || [seen containsObject:key]) return nil;
                    [seen addObject:key];
                }
                return value;
            },
            KyoTokLanguageDefaultsKey: KyoTokBackupChoice(@[ @"en", @"ru" ]),
            KyoTokRegionCodeDefaultsKey: KyoTokBackupChoice([[KyoTokSettings allRegions] valueForKey:@"code"]),
            KyoTokAccentIDDefaultsKey: KyoTokBackupChoice(accents),
            KyoTokPetIDDefaultsKey: KyoTokBackupChoice([[KyoTokSettings allPets] valueForKey:@"identifier"]),
            KyoTokAvatarShapeIDDefaultsKey: KyoTokBackupChoice([[KyoTokSettings allAvatarShapes] valueForKey:@"identifier"]),
            KyoTokAppIconIDDefaultsKey: KyoTokBackupChoice([[KyoTokSettings allAppIcons] valueForKey:@"identifier"]),
            KyoTokProfileEffectIDDefaultsKey: KyoTokBackupChoice([[KyoTokSettings allProfileEffects] valueForKey:@"identifier"]),
            KyoTokNickGradientIDDefaultsKey: KyoTokBackupChoice([gradients arrayByAddingObject:@"custom"]),
            KyoTokNickGradientScopeDefaultsKey: KyoTokBackupChoice(@[ @"all", @"mine" ]),
            KyoTokCustomNickColorsDefaultsKey: ^id(id value) { return KyoTokNormalizedNickColors(value); },
            KyoTokVisualStreakModeDefaultsKey: KyoTokBackupChoice(@[ @"all", @"existing" ]),
            KyoTokVisualStreakDaysDefaultsKey: KyoTokBackupNumber(1, 99999, YES),
            KyoTokStreakModeDefaultsKey: KyoTokBackupChoice(@[ @"emoji", @"sticker" ]),
            KyoTokStreakEmojiDefaultsKey: KyoTokBackupText(64),
            KyoTokStreakStickerIDDefaultsKey: KyoTokBackupText(512),
            KyoTokStreakStickerNameDefaultsKey: KyoTokBackupText(512),
            KyoTokStreakStickerURLDefaultsKey: ^id(id value) {
                if (![value isKindOfClass:NSString.class] || [value length] > 8192) return nil;
                NSURL *url = [NSURL URLWithString:value];
                return url.host.length && !url.user && !url.password && [url.scheme.lowercaseString isEqualToString:@"https"] ? value : nil;
            },
            KyoTokSavedSpeedDefaultsKey: KyoTokBackupNumber(0.5, 3.0, NO),
            KyoTokHoldSpeedDefaultsKey: KyoTokBackupNumber(1.5, 3.0, NO),
            KyoTokFeedStopWordsDefaultsKey: KyoTokBackupText(32768),
            KyoTokFeedMaxDurationDefaultsKey: KyoTokBackupNumber(0, 3600, YES),
            KyoTokScreenTimeLimitDefaultsKey: KyoTokBackupNumber(0, 1440, YES),
            KyoTokPetPosXDefaultsKey: KyoTokBackupNumber(0, 1, NO),
            KyoTokPetPosYDefaultsKey: KyoTokBackupNumber(0, 1, NO),
            KyoTokTabGlassStyleKey: KyoTokBackupChoice(@[ @"clear", @"regular" ]),
            KyoTokTabGlassThemeKey: KyoTokBackupChoice(@[ @"auto", @"dark", @"light" ]),
            KyoTokTabGlassTintIDKey: KyoTokBackupChoice([accents arrayByAddingObject:@"none"]),
            KyoTokTabGlassTintAlphaKey: KyoTokBackupNumber(0, 0.45, NO),
            KyoTokTabGlassRadiusKey: ^id(id value) {
                if (KyoTokBackupNumber(0, 0, NO)(value)) return value;
                return KyoTokBackupNumber(16.0, 34.0, NO)(value);
            },
            KyoTokTabGlassShadowKey: flag,
            KyoTokTabGlassPillKey: flag,
            KyoTokTabGlassPillAlphaKey: KyoTokBackupNumber(0.08, 0.45, NO),
            KyoTokTabGlassAutoFitKey: flag,
            KyoTokLiquidSuiteExpandedKey: flag,
        };
    });
    return rules;
}

static NSError *KyoTokBackupError(NSString *message) {
    return [NSError errorWithDomain:@"app.kyotok.settings-backup" code:1
                            userInfo:@{ NSLocalizedDescriptionKey: KyoTokTr(message) }];
}

+ (NSData *)settingsBackupDataWithError:(NSError **)error {
    NSMutableDictionary *values = [NSMutableDictionary dictionary];
    NSDictionary<NSString *, KyoTokBackupValidator> *rules = KyoTokBackupRules();
    @synchronized(self) {
        NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
        for (NSString *key in rules) {
            if ([key isEqualToString:KyoTokValuesDefaultsKey]) continue;
            id raw = [defaults objectForKey:key];
            if (!raw) continue;
            id value = rules[key](raw);
            if (!value) {
                if (error) *error = KyoTokBackupError(@"Не удалось записать настройки в резервную копию");
                return nil;
            }
            values[key] = value;
        }
        NSMutableDictionary *toggles = [NSMutableDictionary dictionary];
        for (KyoTokSettingItem *item in [self allItems]) toggles[item.identifier] = @([self boolForKey:item.identifier]);
        toggles[KyoTokHideSlideshowsBackupKey] = @([self boolForKey:KyoTokHideSlideshowsBackupKey]);
        values[KyoTokValuesDefaultsKey] = toggles;
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:@{ @"format": @"KyoTok Settings", @"version": @1, @"settings": values }
                                                   options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys error:NULL];
    if (!data || data.length > KyoTokSettingsBackupMaxBytes) {
        if (error) *error = KyoTokBackupError(@"Не удалось записать настройки в резервную копию");
        return nil;
    }
    return data;
}

+ (BOOL)restoreSettingsBackupData:(NSData *)data error:(NSError **)error {
    id root = data.length && data.length <= KyoTokSettingsBackupMaxBytes
        ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
    if (![root isKindOfClass:NSDictionary.class] || [root count] != 3 ||
        ![root[@"format"] isEqual:@"KyoTok Settings"] || !KyoTokBackupNumber(1, 1, YES)(root[@"version"]) ||
        ![root[@"settings"] isKindOfClass:NSDictionary.class]) {
        if (error) *error = KyoTokBackupError(@"Некорректная или неподдерживаемая резервная копия");
        return NO;
    }
    NSDictionary *incoming = root[@"settings"];
    NSDictionary<NSString *, KyoTokBackupValidator> *rules = KyoTokBackupRules();
    NSMutableDictionary *validated = [NSMutableDictionary dictionaryWithCapacity:incoming.count];
    for (NSString *key in incoming) {
        KyoTokBackupValidator validator = rules[key];
        id value = validator ? validator(incoming[key]) : nil;
        if (!value) {
            if (error) *error = KyoTokBackupError(@"Резервная копия содержит недопустимые настройки");
            return NO;
        }
        validated[key] = value;
    }
    if (!validated[KyoTokValuesDefaultsKey] ||
        (validated[KyoTokPetPosXDefaultsKey] == nil) != (validated[KyoTokPetPosYDefaultsKey] == nil)) {
        if (error) *error = KyoTokBackupError(@"Резервная копия содержит недопустимые настройки");
        return NO;
    }

    @synchronized(self) {
        NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
        for (NSString *key in rules) {
            id value = validated[key];
            if (value) [defaults setObject:value forKey:key];
            else [defaults removeObjectForKey:key];
        }
        [[self valuesCache] setDictionary:validated[KyoTokValuesDefaultsKey]];
        KyoTokInvalidateSettingsCaches();
    }
    KyoTokPostSettingChange(@"__restore__");
    return YES;
}

+ (void)resetAll {
    @synchronized(self) {
        [[self valuesCache] removeAllObjects];
        KyoTokInvalidateSettingsCaches();
        NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
        [defaults removeObjectForKey:KyoTokValuesDefaultsKey];
        [defaults removeObjectForKey:KyoTokQuickIDsDefaultsKey];
        [defaults removeObjectForKey:KyoTokSavedSpeedDefaultsKey];
        [defaults removeObjectForKey:KyoTokHoldSpeedDefaultsKey];
        [defaults removeObjectForKey:KyoTokFeedStopWordsDefaultsKey];
        [defaults removeObjectForKey:KyoTokFeedMaxDurationDefaultsKey];
        [defaults removeObjectForKey:KyoTokRegionCodeDefaultsKey];
        [defaults removeObjectForKey:KyoTokAccentIDDefaultsKey];
        [defaults removeObjectForKey:KyoTokPetIDDefaultsKey];
        [defaults removeObjectForKey:KyoTokAvatarShapeIDDefaultsKey];
        [defaults removeObjectForKey:KyoTokAppIconIDDefaultsKey];
        [defaults removeObjectForKey:KyoTokProfileEffectIDDefaultsKey];
        [defaults removeObjectForKey:KyoTokNickGradientIDDefaultsKey];
        [defaults removeObjectForKey:KyoTokNickGradientScopeDefaultsKey];
        [defaults removeObjectForKey:KyoTokCustomNickColorsDefaultsKey];
        [defaults removeObjectForKey:KyoTokScreenTimeLimitDefaultsKey];
        [defaults removeObjectForKey:KyoTokVisualStreakDaysDefaultsKey];
        [defaults removeObjectForKey:KyoTokVisualStreakModeDefaultsKey];
        [defaults removeObjectForKey:KyoTokStreakModeDefaultsKey];
        [defaults removeObjectForKey:KyoTokStreakEmojiDefaultsKey];
        [defaults removeObjectForKey:KyoTokStreakStickerIDDefaultsKey];
        [defaults removeObjectForKey:KyoTokStreakStickerNameDefaultsKey];
        [defaults removeObjectForKey:KyoTokStreakStickerURLDefaultsKey];
        [defaults removeObjectForKey:KyoTokStreakSentDatesDefaultsKey];
        [defaults removeObjectForKey:KyoTokPetPosXDefaultsKey];
        [defaults removeObjectForKey:KyoTokPetPosYDefaultsKey];
        [defaults removeObjectForKey:KyoTokTabGlassStyleKey];
        [defaults removeObjectForKey:KyoTokTabGlassThemeKey];
        [defaults removeObjectForKey:KyoTokTabGlassTintIDKey];
        [defaults removeObjectForKey:KyoTokTabGlassTintAlphaKey];
        [defaults removeObjectForKey:KyoTokTabGlassRadiusKey];
        [defaults removeObjectForKey:KyoTokTabGlassShadowKey];
        [defaults removeObjectForKey:KyoTokTabGlassPillKey];
        [defaults removeObjectForKey:KyoTokTabGlassPillAlphaKey];
        [defaults removeObjectForKey:KyoTokTabGlassAutoFitKey];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter postNotificationName:KyoTokSettingsDidChangeNotification
                                                          object:nil
                                                        userInfo:@{ KyoTokChangedSettingKey: @"__reset__" }];
    });
}

@end
