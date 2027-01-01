#import "KyoTokScreenTime.h"
#import "KyoTokSettings.h"
#import "KyoTokUI.h"
#import <math.h>

NSNotificationName const KyoTokScreenTimeDidChangeNotification = @"KyoTokScreenTimeDidChangeNotification";

static NSString *const KyoTokUsageDefaultsKey = @"KyoTok.dailyUsage";
static NSTimer *KyoTokUsageTimer;
static NSTimeInterval KyoTokUsageCheckpoint = -1;

static NSCalendar *KyoTokUsageCalendar(void) {
    NSCalendar *calendar = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    calendar.timeZone = NSTimeZone.localTimeZone;
    return calendar;
}

static NSString *KyoTokUsageDay(NSDate *now, NSCalendar *calendar) {
    NSDateComponents *date = [calendar components:NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay fromDate:now];
    return [NSString stringWithFormat:@"%04ld-%02ld-%02ld", (long)date.year, (long)date.month, (long)date.day];
}

static NSDictionary *KyoTokUsageForDay(NSString *day) {
    NSDictionary *saved = [NSUserDefaults.standardUserDefaults dictionaryForKey:KyoTokUsageDefaultsKey];
    return [saved[@"day"] isEqual:day] ? saved : nil;
}

static NSTimeInterval KyoTokUsageSinceCheckpoint(NSDate *now, NSCalendar *calendar, NSTimeInterval uptime) {
    if (KyoTokUsageCheckpoint < 0) return 0;
    NSDate *startOfDay = [calendar startOfDayForDate:now];
    return MAX(0, MIN(uptime - KyoTokUsageCheckpoint, [now timeIntervalSinceDate:startOfDay]));
}

static NSTimeInterval KyoTokSavedUsage(NSDictionary *saved) {
    NSNumber *number = saved[@"seconds"];
    if (![number isKindOfClass:NSNumber.class] || !isfinite(number.doubleValue)) return 0;
    return MAX(0, MIN(number.doubleValue, 90000));
}

NSString *KyoTokScreenTimeSummary(void) {
    NSDate *now = NSDate.date;
    NSCalendar *calendar = KyoTokUsageCalendar();
    NSTimeInterval seconds = KyoTokSavedUsage(KyoTokUsageForDay(KyoTokUsageDay(now, calendar))) +
        KyoTokUsageSinceCheckpoint(now, calendar, NSProcessInfo.processInfo.systemUptime);
    NSInteger minutes = (NSInteger)(seconds / 60);
    if (minutes < 60) return [NSString stringWithFormat:KyoTokTr(@"%ld мин"), (long)minutes];
    return [NSString stringWithFormat:KyoTokTr(@"%ld ч %02ld мин"), (long)(minutes / 60), (long)(minutes % 60)];
}

static void KyoTokCommitScreenTime(BOOL active) {
    NSDate *now = NSDate.date;
    NSCalendar *calendar = KyoTokUsageCalendar();
    NSString *day = KyoTokUsageDay(now, calendar);
    NSDictionary *saved = KyoTokUsageForDay(day);
    NSTimeInterval uptime = NSProcessInfo.processInfo.systemUptime;
    NSTimeInterval seconds = KyoTokSavedUsage(saved) + KyoTokUsageSinceCheckpoint(now, calendar, uptime);
    KyoTokUsageCheckpoint = active ? uptime : -1;
    NSInteger limit = [KyoTokSettings screenTimeLimitMinutes];
    NSNumber *previousLimit = saved[@"reminderLimit"];
    BOOL reminded = limit > 0 && [saved[@"reminded"] isEqual:@YES] &&
        (!previousLimit || previousLimit.integerValue == limit);
    if (active && limit > 0 && seconds >= limit * 60 && !reminded) {
        reminded = YES;
        [KyoTokGlassPanel showToast:[NSString stringWithFormat:KyoTokTr(@"Дневной лимит: %ld мин"), (long)limit]];
    }
    [NSUserDefaults.standardUserDefaults setObject:@{ @"day": day, @"seconds": @(seconds), @"reminded": @(reminded), @"reminderLimit": @(limit) }
                                             forKey:KyoTokUsageDefaultsKey];
    [NSNotificationCenter.defaultCenter postNotificationName:KyoTokScreenTimeDidChangeNotification object:nil];
}

static void KyoTokBeginUsageInterval(void) {
    if (KyoTokUsageTimer) return;
    KyoTokCommitScreenTime(YES);
    KyoTokUsageTimer = [NSTimer timerWithTimeInterval:15 repeats:YES block:^(__unused NSTimer *timer) {
        KyoTokCommitScreenTime(YES);
    }];
    KyoTokUsageTimer.tolerance = 1;
    [NSRunLoop.mainRunLoop addTimer:KyoTokUsageTimer forMode:NSRunLoopCommonModes];
}

void KyoTokStartScreenTimeTracking(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        NSOperationQueue *main = NSOperationQueue.mainQueue;
        [center addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:main usingBlock:^(__unused NSNotification *note) {
            KyoTokBeginUsageInterval();
        }];
        [center addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:main usingBlock:^(__unused NSNotification *note) {
            [KyoTokUsageTimer invalidate];
            KyoTokUsageTimer = nil;
            KyoTokCommitScreenTime(NO);
        }];
        [center addObserverForName:UIApplicationSignificantTimeChangeNotification object:nil queue:main usingBlock:^(__unused NSNotification *note) {
            KyoTokCommitScreenTime(KyoTokUsageTimer != nil);
        }];
        [center addObserverForName:KyoTokSettingsDidChangeNotification object:nil queue:main usingBlock:^(NSNotification *note) {
            NSString *key = note.userInfo[KyoTokChangedSettingKey];
            if ([@[ @"screen_time_limit", @"__restore__", @"__reset__" ] containsObject:key ?: @""]) {
                KyoTokCommitScreenTime(KyoTokUsageTimer != nil);
            }
        }];
        if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) KyoTokBeginUsageInterval();
    });
}
