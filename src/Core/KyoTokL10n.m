#import "KyoTokL10n.h"
#import "KyoTokSettings.h"

@interface AWELanguageManager : NSObject
+ (instancetype)sharedInstance;
- (NSString *)currentLanguage;
@end

NSString *KyoTokSupportedLanguageCode(NSString *identifier) {
    if (![identifier isKindOfClass:NSString.class]) return nil;
    NSString *code = [[identifier stringByReplacingOccurrencesOfString:@"_" withString:@"-"]
        componentsSeparatedByString:@"-"].firstObject.lowercaseString;
    if ([code isEqualToString:@"ru"] || [code isEqualToString:@"en"]) return code;
    return nil;
}

NSString *KyoTokDetectedLanguageCode(void) {
    Class managerClass = NSClassFromString(@"AWELanguageManager");
    AWELanguageManager *manager = [managerClass respondsToSelector:@selector(sharedInstance)] ? [managerClass sharedInstance] : nil;
    NSString *app = [manager respondsToSelector:@selector(currentLanguage)] ? [manager currentLanguage] : nil;
    for (NSString *identifier in @[ app ?: @"", NSBundle.mainBundle.preferredLocalizations.firstObject ?: @"",
                                   NSLocale.preferredLanguages.firstObject ?: @"" ]) {
        if ([KyoTokSupportedLanguageCode(identifier) isEqualToString:@"ru"]) return @"ru";
    }
    return @"en";
}

NSString *KyoTokL(NSString *ru, NSString *en) {
    if ([KyoTokSettings isRussianLanguage]) {
        return ru ?: en ?: @"";
    }
    return en ?: ru ?: @"";
}

static NSDictionary<NSString *, NSString *> *KyoTokEnglishTable(void) {
    static NSDictionary<NSString *, NSString *> *table;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = @{
            // Sections
            @"Лента": @"Feed",
            @"Фильтры, комментарии, числа и даты": @"Filters, comments, numbers & dates",
            @"Репосты": @"Reposts",
            @"Автоматизация своих видео и фильтры": @"Own-post automation & repost filters",
            @"Текст, долгий лайк, комменты и свои видео": @"Notes, long-press, replies & own posts",
            @"Загрузки": @"Downloads",
            @"Без логотипа и копирование текста": @"Watermark-free saves & text copy",
            @"Плеер": @"Player",
            @"Скорость, фон, прокрутка и камера": @"Speed, background, auto-scroll & camera",
            @"Приватность": @"Privacy",
            @"Призрак, время, огоньки и регион": @"Ghost mode, timestamps, streaks & region",
            @"Оформление": @"Appearance",
            @"Баннер, эффекты, питомец, иконки и док": @"Banner, effects, pet, icons & dock",
            @"Система": @"System",
            @"Язык, запросы оценок и сброс": @"Language, review prompts & reset",
            @"Запросы оценок и сброс": @"Review prompts & reset",
            @"Экспериментально": @"Experimental",
            @"Стеклянный редизайн и опции TikTok": @"Glass redesign & TikTok options",
            @"Стеклянный редизайн и опции TikTok 48.3": @"Glass redesign & TikTok options",
            @"Внутренние переключатели TikTok 48.3": @"Internal TikTok 48.3 switches",

            // Feed items
            @"Без рекламы": @"Ad Blocker",
            @"Скрывать промо в ленте и при старте": @"Hide sponsored posts and launch ads",
            @"Без эфиров": @"Hide Livestreams",
            @"Пропускать прямые трансляции": @"Skip live broadcasts in feed",
            @"Без магазина и опросов": @"Hide Shop & Polls",
            @"Скрывать корзины, промо и опросы в ленте": @"Hide shop carts, promo cards & surveys",
            @"Фильтры ленты": @"Feed Filters",
            @"Стоп-слова, лимит длины и пропуск слайдшоу": @"Stop-words, max duration & skip slideshows",
            @"Чистый экран": @"Clean Feed",
            @"Скрыть кнопки и подписи поверх видео": @"Hide overlay buttons and captions",
            @"Подтверждать лайк": @"Confirm Like",
            @"Спрашивать перед постановкой лайка": @"Ask before liking a video",
            @"Подтверждать подписку": @"Confirm Follow",
            @"Спрашивать перед нажатием «+»": @"Ask before tapping the “+” button",
            @"Точные числа": @"Exact Numbers",
            @"Показывать 12 483 вместо 12.5K": @"Show 12 483 instead of 12.5K",
            @"Точные даты": @"Exact Dates",
            @"Дата и время вместо «2д»": @"Full date & time instead of “2d”",
            @"Поиск по комментариям": @"Comment Search",
            @"Кнопка поиска в шторке комментариев": @"Search button inside the comments sheet",
            @"Не скрывать дизлайкнутые": @"Show Disliked Comments",
            @"Показывать свёрнутые комментарии": @"Keep downvoted comments expanded",

            // Repost items
            @"Подтверждать репост": @"Confirm Repost",
            @"Спрашивать перед ручным репостом видео": @"Ask before manually reposting a video",
            @"Стеклянные репосты": @"Glass Reposts",
            @"Нативный Liquid Glass на пузыре репостов": @"Native Liquid Glass on repost bubbles",
            @"Текст к репосту": @"Repost Notes",
            @"Поле заметки при репосте видео": @"Note input when reposting videos",
            @"Репост долгим лайком": @"Long-Press Like to Repost",
            @"Удержание кнопки лайка для репоста": @"Hold the like button to repost",
            @"Лайки на репостах": @"Repost Likes",
            @"Реакции на чужие репосты в пузыре": @"React to others' reposts in the bubble",
            @"Комменты и лайки репостов": @"Repost Replies & Likes",
            @"A/B флаг ответов, лайков и @упоминаний": @"A/B flag for replies, likes & @mentions",
            @"Репост своих видео": @"Repost Own Videos",
            @"Разрешить репостить собственные ролики": @"Allow reposting your own videos",
            @"Авторепост своих видео": @"Auto-Repost Own Videos",
            @"Автоматически репостить после публикации": @"Automatically repost your new & existing posts",
            @"Автолайк своих видео": @"Auto-Like Own Videos",
            @"Автоматически лайкать после публикации": @"Automatically like your new & existing posts",
            @"Репост комментариев": @"Comment Reposts",
            @"Пункт «Репост» в меню комментария": @"Add “Repost” option to comments",
            @"Только от подписок": @"Following Only Reposts",
            @"Скрывать репосты незнакомых авторов": @"Hide reposts from non-following accounts",
            @"Без метки репоста в ЛС": @"Hide DM Repost Tag",
            @"Не показывать метку репоста в переписке": @"Remove repost badge in DM chats",

            // Downloads items
            @"Без водяного знака": @"No Watermark",
            @"Сохранять видео и фото без логотипа": @"Save videos and photos without logo",
            @"Снять запрет скачивания": @"Force Download",
            @"Разрешить сохранение любых роликов": @"Allow saving restricted videos",
            @"Копирование текста": @"Copy Text",
            @"Удержание на описании или комментарии": @"Long-press captions or comments to copy",
            @"Чистые ссылки": @"Clean Share Links",
            @"Убирать трекинг-параметры при копировании": @"Strip tracking params from copied URLs",
            @"Меню скачивания": @"Download Options",
            @"Выбирать качество видео и сохранять фото и звук": @"Choose video quality and save photos and audio",
            @"Подготовка звука…": @"Preparing audio…",
            @"Не удалось экспортировать файл": @"Couldn’t export the file",
            @"Не удалось экспортировать выбранные фото": @"Couldn’t export the selected photos",
            @"Не удалось открыть меню скачивания": @"Couldn’t open download options",
            @"Скачивание фото…": @"Downloading photos…",
            @"Скачивание видео…": @"Downloading video…",
            @"Сохранить текущее фото": @"Save Current Photo",
            @"Выбрать фото": @"Choose a Photo",
            @"Сохранить все фото": @"Save All Photos",
            @"Скачать видео": @"Download Video",
            @"Скачать фото": @"Download Photos",
            @"Скачать": @"Download",
            @"Скачать звук": @"Download Audio",
            @"Скачать звук · MP3": @"Download Audio · MP3",
            @"Скачать звук · M4A": @"Download Audio · M4A",
            @"KyoTok Звук.mp3": @"KyoTok Audio.mp3",
            @"KyoTok Звук.m4a": @"KyoTok Audio.m4a",
            @"Не удалось экспортировать звук": @"Couldn’t export the audio",
            @"Звуковая дорожка защищена": @"The audio track is protected",
            @"В файле нет звуковой дорожки": @"The file has no audio track",
            @"Нет ссылки на звук": @"No audio URL is available",
            @"Потоковое аудио недоступно для скачивания": @"Streaming audio is unavailable for download",
            @"Файл экспортирован": @"File exported",
            @"Закрыть": @"Close",
            @"Куда сохранить?": @"Where to Save?",
            @"Поделиться или сохранить в Файлы": @"Share or Save to Files",
            @"Сохранить в Фото": @"Save to Photos",
            @"Сохранено в Фото": @"Saved to Photos",
            @"Фото %lu": @"Photo %lu",
            @"Исходное качество": @"Original Quality",
            @"%ld кбит/с": @"%ld kbps",
            @"Отмена": @"Cancel",

            // Player items
            @"Автопрокрутка": @"Auto-Scroll",
            @"Следующий ролик после окончания": @"Advance to next video when finished",
            @"Запоминать скорость": @"Remember Speed",
            @"Сохранять 1.5× / 2× между видео": @"Keep 1.5× / 2× speed across videos",
            @"Удержание для скорости": @"Hold for Speed",
            @"Зажми край видео для 1.5×–3× скорости": @"Hold video edge for 1.5×–3× playback",
            @"Тихий старт": @"Mute on Launch",
            @"Запускать без звука до нажатия громкости": @"Start muted until you change volume or unmute",
            @"Фоновый режим": @"Background Audio",
            @"Продолжать звук при сворачивании": @"Keep audio playing in background",
            @"Заполнение экрана": @"Fill Screen",
            @"Масштабировать без чёрных полос": @"Scale video without black bars",
            @"Камера 60 FPS": @"60 FPS Camera",
            @"Съёмка с частотой 60 кадров/с": @"Record video at 60 frames per second",
            @"Анти-HDR": @"Disable HDR",
            @"Отключить повышенную яркость HDR": @"Turn off blinding HDR peak brightness",
            @"120 Гц ProMotion": @"120 Hz ProMotion",
            @"Частота интерфейса до 120 FPS": @"Run interface animations up to 120 FPS",
            @"Быстрый режим": @"Fast Mode",
            @"Меньше задержек на переходах": @"Reduce transition delays",

            // Privacy items
            @"Призрак (чтение)": @"Ghost Read",
            @"Не отправлять отметку о прочтении": @"Don't send read receipts or story views",
            @"Скрыть «печатает…»": @"Hide Typing",
            @"Не показывать статус набора в чатах": @"Don't broadcast typing indicator in DMs",
            @"Время сообщений": @"Message Timestamps",
            @"Показывать ЧЧ:ММ у каждого сообщения": @"Show HH:MM next to every DM bubble",
            @"Анти-удаление ЛС": @"Anti-Revoke DMs",
            @"Хранить входящие сообщения с пометкой об удалении": @"Keep incoming text messages and mark them when recalled",
            @"удалено": @"deleted",
            @"Сохранённые ЛС": @"Saved DMs",
            @"Сохранённых удалённых сообщений пока нет": @"No recalled messages saved yet",
            @"Очистить копии ЛС": @"Clear Saved DMs",
            @"Удалить сохранённые копии сообщений с этого устройства?": @"Delete saved message copies from this device?",
            @"Копии ЛС очищены": @"Saved DMs cleared",
            @"Без стопки видео в ЛС": @"Unstack DM Videos",
            @"Показывать присланные видео по отдельности": @"Show shared videos individually in DMs",
            @"Ссылки в Safari": @"Open Links in Safari",
            @"Открывать внешние сайты в браузере": @"Open external URLs in Safari",
            @"Автопродление огоньков": @"Auto-Renew Streaks",
            @"Отправлять стик всем с огоньком при входе": @"Send fire or sticker to active streaks on launch",
            @"Визуальные огоньки": @"Visual Streaks",
            @"Показать выбранные дни на огоньках локально": @"Display custom streak days locally",

            // Appearance items
            @"Питомец": @"Pixel Pet",
            @"Пиксельный спутник в ленте и баннере": @"Pixel companion in feed and banner",
            @"Гравитация питомца": @"Pet Gravity",
            @"Падает и приземляется на текст и края панелей": @"Falls and lands on text and panel edges",
            @"Снег на баннере": @"Banner Snow",
            @"Интерактивный снегопад и сугроб": @"Interactive snowfall and snowdrift",
            @"Защита OLED": @"OLED Dimming",
            @"Приглушить яркость панелей и иконок": @"Dim bars and icons to protect OLED",
            @"Скруглённые обложки": @"Rounded Covers",
            @"Мягкие углы превью в профиле": @"Soft corners on profile video covers",
            @"Градиент ников": @"Nickname Gradients",
            @"Мерцание ников": @"Nickname Shimmer",
            @"Мягкий блик поверх градиента": @"Sweep a soft highlight over the gradient",
            @"Свои цвета": @"Custom Colors",
            @"Введите два или три цвета в формате #RRGGBB": @"Enter two or three colors in #RRGGBB format",
            @"Третий цвет (необязательно)": @"Third color (optional)",
            @"Проверьте HEX-коды цветов": @"Check the HEX color codes",
            @"Цветной градиент для имён пользователей": @"Colorful gradient tint on usernames",
            @"Плавающее стекло дока (iOS 26+)": @"Floating Liquid Glass dock (iOS 26+)",
            @"Мат и блюр дока": @"Matte Dock Blur",
            @"Матовая подложка под нижним баром": @"Frosted backdrop under the bottom bar",

            // System items
            @"Экспорт настроек": @"Export Settings",
            @"Поделиться резервной копией JSON": @"Share a JSON backup",
            @"Импорт настроек": @"Import Settings",
            @"Восстановить из файла JSON": @"Restore from a JSON file",
            @"Заменить текущие настройки данными из резервной копии?": @"Replace your current settings with this backup?",
            @"Восстановить": @"Restore",
            @"Настройки восстановлены": @"Settings restored",
            @"Настройки восстановлены, но iOS не сменила иконку": @"Settings restored. iOS couldn’t change the app icon.",
            @"Не удалось прочитать файл настроек": @"Couldn’t read the settings file",
            @"Не удалось записать настройки в резервную копию": @"Couldn’t write the settings backup",
            @"Некорректная или неподдерживаемая резервная копия": @"Invalid or unsupported settings backup",
            @"Резервная копия содержит недопустимые настройки": @"The backup contains invalid settings",
            @"Экранное время сегодня": @"Screen Time Today",
            @"Дневной лимит: %ld мин": @"Daily limit: %ld min",
            @"Дневной лимит выключен": @"Daily limit off",
            @"Дневной лимит": @"Daily Limit",
            @"Введите лимит в минутах (от 1 до 1440). 0 выключает напоминание.": @"Enter a limit in minutes (1–1440). Enter 0 to turn off the reminder.",
            @"Введите число от 0 до 1440": @"Enter a number from 0 to 1440",
            @"%ld мин": @"%ld min",
            @"%ld ч %02ld мин": @"%ld hr %02ld min",
            @"Face ID для Входящих": @"Face ID for Inbox",
            @"Защищать Входящие и переписку биометрией или кодом-паролем": @"Protect Inbox and direct messages with biometrics or a passcode",
            @"Face ID для настроек KyoTok": @"Face ID for KyoTok Settings",
            @"Запрашивать биометрию или код-пароль при открытии настроек KyoTok": @"Require biometrics or a passcode to open KyoTok settings",
            @"Открыть «Входящие» и переписку": @"Unlock Inbox and direct messages",
            @"Не удалось проверить устройство": @"Couldn’t authenticate on this device",
            @"Открыть настройки KyoTok": @"Open KyoTok settings",
            @"Блок обновлений": @"Block Force Update",
            @"Скрывать принудительные окна обновления TikTok": @"Suppress mandatory TikTok update alerts",
            @"Без окон оценки": @"Quiet StoreKit",
            @"Отключить системные запросы рейтинга": @"Disable system App Store rating popups",

            // Experimental & Liquid Suite items
            @"Вибро при свайпе": @"Swipe Haptics",
            @"Тактильный отклик в ленте и вкладках": @"Haptic feedback on feed and tab swipes",
            @"Анимация темы вверху": @"Top Tab Theme Anim",
            @"Переход верхней панели при скролле": @"Animate top bar theme while scrolling",
            @"Плавная смена темы": @"Smooth Theme Switch",
            @"Упростить анимацию вкладок сверху": @"Smoother top tab theme transitions",
            @"Быстрые бейджи": @"Fast Inbox Badges",
            @"Ускоренное обновление счётчиков чатов": @"Faster unread chat badge updates",
            @"Выбор фото при публикации": @"Classic Media Picker",
            @"Классическая панель выбора клипов": @"Classic clip selection panel on upload",
            @"Стекло панелей": @"Glass Panels",
            @"Нативные шторы, меню, поповеры и диалоги": @"Native sheets, menus, popovers & dialogs",
            @"Чистый плеер": @"Clean Player",
            @"Скрыть «Найти по изображению» на паузе": @"Hide visual search overlay on pause",
            @"Экспериментальный редизайн панелей и кнопок": @"Experimental glass redesign across TikTok",
            @"Боковое меню": @"Side Drawer",
            @"Дымчатая стеклянная шторка профиля и пилюли": @"Frosted glass profile drawer & pills",
            @"Комментарии": @"Comments",
            @"Стеклянная шторка и поле ввода комментариев": @"Glass comments sheet & input bar",
            @"Шторы и меню TUX": @"TUX Sheets & Menus",
            @"Меню, диалоги, поповеры и модалки": @"Menus, dialogs, popovers & modals",
            @"Меню «Поделиться»": @"Share Sheet",
            @"Панель отправки и нижние листы действий": @"Share panel and bottom action sheets",
            @"Чаты (шапка и ввод)": @"Chat Chrome",
            @"Стеклянное поле сообщения и верхняя панель": @"Glass message input & chat header",
            @"Кнопки и верх профиля": @"Profile Header",
            @"Пилюли навигации и кнопки шапки профиля": @"Glass pills on profile navigation bar",
            @"Верх ленты": @"Feed Top Bar",
            @"Пилюли LIVE, поиска и вкладок сверху": @"Glass LIVE, search & top feed tabs",
            @"Строка поиска": @"Search Bar",
            @"Стеклянная капсула поля поиска": @"Glass search bar capsule",
            @"Входящие": @"Inbox Chrome",
            @"Верхняя панель, фильтры и вкладки чатов": @"Top bar, filters & chat tabs",
            @"Страницы настроек": @"Settings Pages",
            @"Дымчатое стекло и навигация в настройках TikTok": @"Smoked glass styling in TikTok Settings",
            @"Кнопки справа в ленте": @"Feed Right Rail",
            @"Стеклянные кружки под лайк, комменты и репост": @"Glass silhouettes on feed action buttons",
            @"Тосты и кнопки": @"Toasts & Buttons",
            @"Риск белых плашек (Button, Toast, Notice)": @"May show bright plates (Button, Toast, Notice)",

            // Regions
            @"По умолчанию": @"System Default",
            @"США": @"United States",
            @"Великобритания": @"United Kingdom",
            @"Германия": @"Germany",
            @"Япония": @"Japan",
            @"Южная Корея": @"South Korea",
            @"Франция": @"France",
            @"Канада": @"Canada",
            @"Польша": @"Poland",
            @"Турция": @"Turkey",
            @"Казахстан": @"Kazakhstan",
            @"Украина": @"Ukraine",
            @"Бразилия": @"Brazil",

            // Accents
            @"Лёд": @"Ice",
            @"Сапфир": @"Sapphire",
            @"Мята": @"Mint",
            @"Коралл": @"Coral",
            @"Янтарь": @"Amber",
            @"Роза": @"Rose",

            // Pets
            @"Кот": @"Cat",
            @"Рыжий мурлыка": @"Ginger kitty",
            @"Лис": @"Fox",
            @"Лесной хитрец": @"Forest trickster",
            @"Пингвин": @"Penguin",
            @"Северный друг": @"Arctic buddy",
            @"Сиба": @"Shiba",
            @"Верный пёс": @"Loyal pup",
            @"Бойкиссер": @"Boykisser",
            @"Пухлый и милый": @"Chubby & cute",

            // Avatar shapes
            @"Круг": @"Circle",
            @"Сквиркл": @"Squircle",
            @"Квадрат": @"Square",
            @"Шестиуг.": @"Hexagon",
            @"Ромб": @"Diamond",
            @"Сердце": @"Heart",
            @"Волна": @"Wavy",

            // App icons
            @"Классик": @"Classic",
            @"Мороз": @"Frost",
            @"Весна": @"Spring",
            @"Лето": @"Summer",
            @"Осень": @"Autumn",
            @"Закат": @"Sunset",
            @"Хэллоуин": @"Halloween",
            @"Рождество": @"Christmas",

            // Profile effects
            @"Нет": @"None",
            @"Снег": @"Snow",
            @"Листья": @"Leaves",
            @"Сакура": @"Sakura",
            @"Дождь": @"Rain",
            @"Светлячки": @"Fireflies",
            @"Искры": @"Sparks",
            @"Матрица": @"Matrix",

            // Nickname gradients (shared names Лёд/Мята/Сакура/Закат already mapped above)
            @"Аврора": @"Aurora",
            @"Огонь": @"Fire",
            @"Кибер": @"Cyber",
            @"Золото": @"Gold",

            // Misc summaries
            @"Стикер": @"Sticker",
            @"🔥 Огонь": @"🔥 Fire",
        };
    });
    return table;
}

NSString *KyoTokTr(NSString *ru) {
    if (!ru.length || [KyoTokSettings isRussianLanguage]) {
        return ru ?: @"";
    }
    NSString *en = KyoTokEnglishTable()[ru];
    return en ?: ru;
}
