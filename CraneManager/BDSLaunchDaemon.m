#import <Foundation/Foundation.h>
#import <stdlib.h>
#import <dlfcn.h>
#import <spawn.h>
#import <sys/file.h>
#import <sys/stat.h>
#import <signal.h>
#import <sys/wait.h>
#import <unistd.h>
#import <string.h>
#import <limits.h>
#import <mach-o/dyld.h>
#import <notify.h>
#import "../Shared/BDSLaunchState.h"

// 12.20.09：版本号跟着管理器。自动关闭调度不变，由 WakeOpen 上滑式彻底清除极速并锁屏。
// 12.20.08：新增运行后定时关闭调度，到期发送 com.bds.wakeclose 交由 WakeOpen 关闭极速并锁屏。
// 12.20.07：版本号跟着管理器。定时状态共用锁逻辑不变。
// 12.20.06：版本号跟着管理器。定时状态共用锁逻辑不变。
// 12.20.05：版本号跟着管理器。定时状态共用锁逻辑不变。
// 12.20.04：版本号跟着插件。定时状态共用锁逻辑不变。
// 12.20.03：版本号跟着插件。定时状态共用锁逻辑不变。
// 12.20.02：心跳和定时状态同管理器、亮屏包共用一把写入锁。
// 12.20.01：编号改到 12 月 20 日。到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.31：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.30：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.29：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.28：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.27：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.26：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.25：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.24：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.23：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.22：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.21：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.20：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.19：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.18：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.17：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.16：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.15：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.14：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.13：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.12：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.11：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.10：到点仍只发一次通知。解开后仍等 2 秒再打开。
// 12.17.09：到点仍只发一次通知。解开后立刻打开。
// 12.17.08：到点仍只发一次通知。解开后的等待改成 2 秒。
// 12.17.07：到点仍只发一次通知。亮屏后的等待改在 SpringBoard 插件里。
// 12.17.06：到点仍只发一次通知。状态改成系统版本、解锁前后的 isUILocked、有没有打开。
// 12.17.05：到点改为 notify_post("com.bds.wakeopen")，由只注入 SpringBoard 的插件点亮、解锁、打开。
// 12.17.03：只有手机用户 uiopen 成功才算打开。按包名打开也会被系统收下，但不会点亮屏幕，还会挡住重试。
// 12.17.02：改回手机用户执行 uiopen baiduboxlite://。这是锁屏会自己亮的那条命令，会带出「在百度中打开？」。
// 12.16.16：打开请求本身改到手机用户里发。12.16.15 只挪了点亮函数，打开仍在 root，锁屏还是不执行。
// 12.16.15：点亮屏幕改到手机用户里做。root 里点亮，锁屏时这台手机不认。
// 12.16.03：锁屏后按包名直接打开，不用网址，避免弹出「在百度中打开？」。
// 12.16.12：程序路径跟管理器同一目录。锁被别的进程占着时写出原因，避免看起来像没启动。
// 12.16.11：挂在系统后台，单独写 daemonHeartbeat。息屏时先点亮屏幕，再用手机用户打开。
// 12.16.10：由系统后台拉起，管理器退到后台或锁屏后仍看时间。到点先点亮屏幕再打开。
// 12.16.08：到点用 baiduboxlite:// 打开。这一次没打开成功就继续试，同一天再保存一次就按新的时间再开。
// 12.16.06：管理器打开时也会拉起这一进程。已经有一份在跑就退出。
// 12.16.05：按保存时随机到的那一分钟打开，并记下年月日时分。
// 12.16.04：安装后由 launchd 拉起。到点用手机用户执行 uiopen，屏幕会亮。

extern char **environ;

static NSString * const BDSLaunchBundleID = @"com.baidu.BaiduMobileInfo";
static NSString * const BDSLaunchConfigPath = @"/var/mobile/Library/Preferences/com.codex.bdspoofer.launch.plist";

static NSInteger BDSInt(NSDictionary *dict, NSString *key, NSInteger fallback) {
    id value = dict[key];
    if ([value respondsToSelector:@selector(integerValue)]) return [value integerValue];
    return fallback;
}

static int BDSSpawn(const char *path, char *const argv[], BOOL asMobile) {
    posix_spawnattr_t attr;
    posix_spawnattr_init(&attr);
    if (asMobile) {
        int (*setPersona)(void *, uid_t, uint32_t) = (int (*)(void *, uid_t, uint32_t))dlsym(RTLD_DEFAULT, "posix_spawnattr_set_persona_np");
        int (*setUid)(void *, uid_t) = (int (*)(void *, uid_t))dlsym(RTLD_DEFAULT, "posix_spawnattr_set_persona_uid_np");
        int (*setGid)(void *, uid_t) = (int (*)(void *, uid_t))dlsym(RTLD_DEFAULT, "posix_spawnattr_set_persona_gid_np");
        BOOL personaReady = setPersona && setUid && setGid &&
            setPersona(&attr, 99, 1) == 0 && setUid(&attr, 501) == 0 && setGid(&attr, 501) == 0;
        if (!personaReady) {
            posix_spawnattr_destroy(&attr);
            posix_spawnattr_init(&attr);
        }
    }
    pid_t pid = 0;
    int rc = posix_spawn(&pid, path, NULL, &attr, argv, environ);
    posix_spawnattr_destroy(&attr);
    if (rc != 0) return rc;
    int status = 0;
    if (waitpid(pid, &status, 0) < 0) return -1;
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
}

static BOOL BDSCallWorkspaceBool(id workspace, SEL sel, id arg) {
    if (!workspace || ![workspace respondsToSelector:sel]) return NO;
    NSMethodSignature *sig = [workspace methodSignatureForSelector:sel];
    if (!sig || sig.numberOfArguments != 3) return NO;
    const char *ret = sig.methodReturnType;
    if (!ret || (ret[0] != 'B' && ret[0] != 'c')) return NO;
    NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
    inv.selector = sel;
    inv.target = workspace;
    __unsafe_unretained id unsafeArg = arg;
    [inv setArgument:&unsafeArg atIndex:2];
    [inv invoke];
    BOOL value = NO;
    [inv getReturnValue:&value];
    return value;
}

static NSString *BDSSelfPath(void) {
    char buf[PATH_MAX];
    uint32_t size = sizeof(buf);
    if (_NSGetExecutablePath(buf, &size) != 0) return nil;
    char resolved[PATH_MAX];
    if (realpath(buf, resolved)) return [NSString stringWithUTF8String:resolved];
    return [NSString stringWithUTF8String:buf];
}

static void BDSWakeScreen(void) {
    void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW);
    if (iokit) {
        uint32_t (*declareActivity)(CFStringRef, uint32_t, uint32_t *) = dlsym(iokit, "IOPMAssertionDeclareUserActivity");
        if (declareActivity) {
            uint32_t assertionID = 0;
            declareActivity(CFSTR("BDSLaunch"), 0, &assertionID);
        }
    }
    void *handle = dlopen("/System/Library/PrivateFrameworks/SpringBoardServices.framework/SpringBoardServices", RTLD_NOW);
    if (!handle) return;
    void (*undim)(void) = dlsym(handle, "SBSUndimScreen");
    if (undim) undim();
}

static BOOL BDSPostWake(NSString **errorOut) {
    uint32_t rc = notify_post("com.bds.wakeopen");
    if (rc != 0) {
        if (errorOut) *errorOut = [NSString stringWithFormat:@"通知没发出，码 %u", rc];
        return NO;
    }
    return YES;
}

static BOOL BDSPostClose(NSString **errorOut) {
    uint32_t rc = notify_post("com.bds.wakeclose");
    if (rc != 0) {
        if (errorOut) *errorOut = [NSString stringWithFormat:@"关闭通知没发出，码 %u", rc];
        return NO;
    }
    return YES;
}

static NSCalendar *BDSCalendar(void) {
    NSCalendar *calendar = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    calendar.timeZone = NSTimeZone.systemTimeZone;
    return calendar;
}

static NSString *BDSDayKey(NSDate *date) {
    NSDateComponents *parts = [BDSCalendar() components:NSCalendarUnitYear|NSCalendarUnitMonth|NSCalendarUnitDay fromDate:date];
    return [NSString stringWithFormat:@"%04ld-%02ld-%02ld", (long)parts.year, (long)parts.month, (long)parts.day];
}

static NSString *BDSClockText(NSDate *date) {
    NSDateComponents *parts = [BDSCalendar() components:NSCalendarUnitYear|NSCalendarUnitMonth|NSCalendarUnitDay|NSCalendarUnitHour|NSCalendarUnitMinute fromDate:date];
    return [NSString stringWithFormat:@"%ld年%02ld月%02ld日 %02ld时%02ld分",
            (long)parts.year, (long)parts.month, (long)parts.day, (long)parts.hour, (long)parts.minute];
}

static NSDate *BDSDateAtMinute(NSDate *day, NSInteger minute) {
    NSCalendar *calendar = BDSCalendar();
    NSDateComponents *parts = [calendar components:NSCalendarUnitYear|NSCalendarUnitMonth|NSCalendarUnitDay fromDate:day];
    parts.hour = minute / 60;
    parts.minute = minute % 60;
    parts.second = 0;
    return [calendar dateFromComponents:parts];
}

static NSDate *BDSPickLaunchDate(NSInteger start, NSInteger end, NSDate *now) {
    NSCalendar *calendar = BDSCalendar();
    NSDate *tomorrow = [calendar dateByAddingUnit:NSCalendarUnitDay value:1 toDate:now options:0];
    NSMutableArray<NSDate *> *choices = [NSMutableArray array];
    void (^consider)(NSDate *, NSInteger) = ^(NSDate *day, NSInteger minute) {
        NSDate *when = BDSDateAtMinute(day, minute);
        if (when && [when timeIntervalSinceDate:now] >= -59) [choices addObject:when];
    };
    if (start <= end) {
        for (NSInteger minute = start; minute <= end; minute++) consider(now, minute);
        if (!choices.count) for (NSInteger minute = start; minute <= end; minute++) consider(tomorrow, minute);
    } else {
        for (NSInteger minute = start; minute < 24 * 60; minute++) consider(now, minute);
        for (NSInteger minute = 0; minute <= end; minute++) consider(now, minute);
        for (NSInteger minute = 0; minute <= end; minute++) consider(tomorrow, minute);
        if (!choices.count) for (NSInteger minute = start; minute < 24 * 60; minute++) consider(tomorrow, minute);
    }
    if (!choices.count) return BDSDateAtMinute(tomorrow, start);
    return choices[arc4random_uniform((uint32_t)choices.count)];
}

static void BDSWritePlan(NSMutableDictionary *config, NSDate *when) {
    NSDateComponents *parts = [BDSCalendar() components:NSCalendarUnitHour|NSCalendarUnitMinute fromDate:when];
    config[@"plannedDay"] = BDSDayKey(when);
    config[@"plannedHour"] = @(parts.hour);
    config[@"plannedMinute"] = @(parts.minute);
    config[@"plannedText"] = BDSClockText(when);
    [config writeToFile:BDSLaunchConfigPath atomically:YES];
    const char *path = BDSLaunchConfigPath.fileSystemRepresentation;
    chmod(path, 0666);
    chown(path, 501, 501);
}

int main(int argc, char *argv[]) {
    @autoreleasepool {
        (void)argc; (void)argv;
        signal(SIGHUP, SIG_IGN);
        int lockfd = open("/var/mobile/Library/Preferences/com.codex.bdspoofer.launch.lock", O_CREAT | O_RDWR, 0666);
        if (lockfd >= 0 && flock(lockfd, LOCK_EX | LOCK_NB) != 0) {
            BDSWriteLaunchState(@{@"startDetail": @"后台锁被占着"});
            return 0;
        }
        [NSTimeZone resetSystemTimeZone];
        while (1) @autoreleasepool {
            BDSWriteLaunchState(@{@"heartbeat": NSDate.date, @"daemonHeartbeat": NSDate.date});
            NSMutableDictionary *config = [[NSDictionary dictionaryWithContentsOfFile:BDSLaunchConfigPath] mutableCopy];
            if ([config[@"enabled"] boolValue]) {
                NSInteger start = BDSInt(config, @"startHour", 9) * 60 + BDSInt(config, @"startMinute", 0);
                NSInteger end = BDSInt(config, @"endHour", 12) * 60 + BDSInt(config, @"endMinute", 0);
                NSString *plannedDay = [config[@"plannedDay"] isKindOfClass:NSString.class] ? config[@"plannedDay"] : @"";
                NSString *today = BDSDayKey(NSDate.date);
                if (!plannedDay.length || [plannedDay compare:today] == NSOrderedAscending) {
                    BDSWritePlan(config, BDSPickLaunchDate(start, end, NSDate.date));
                } else if ([plannedDay isEqualToString:today]) {
                    NSInteger hour = BDSInt(config, @"plannedHour", -1);
                    NSInteger minute = BDSInt(config, @"plannedMinute", -1);
                    NSDateComponents *nowParts = [BDSCalendar() components:NSCalendarUnitHour|NSCalendarUnitMinute fromDate:NSDate.date];
                    NSString *token = [config[@"plannedText"] isKindOfClass:NSString.class] ? config[@"plannedText"] : @"";
                    NSInteger nowMin = nowParts.hour * 60 + nowParts.minute;
                    NSInteger planMin = hour * 60 + minute;
                    if (hour >= 0 && minute >= 0 && nowMin >= planMin && token.length) {
                        int claim = open("/var/mobile/Library/Preferences/com.codex.bdspoofer.launch.claim", O_CREAT | O_RDWR, 0666);
                        if (claim >= 0) flock(claim, LOCK_EX);
                        NSDictionary *state = [NSDictionary dictionaryWithContentsOfFile:BDSLaunchStatePath];
                        if (![state[@"wakeTried"] isEqualToString:token] && ![state[@"lastWindow"] isEqualToString:token]) {
                            NSDate *posted = NSDate.date;
                            BOOL saved = BDSWriteLaunchState(@{
                                @"wakeTried": token,
                                @"wakePosted": posted,
                                @"wakeSystemText": @"还不知道",
                                @"wakeLockedBeforeText": @"还不知道",
                                @"wakeLockedAfterText": @"还不知道",
                                @"wakeOpenText": @"还没有结果",
                                @"lastError": @"",
                            });
                            NSString *error = nil;
                            if (saved && !BDSPostWake(&error)) {
                                BDSWriteWakeState(posted, @{
                                    @"wakeTried": @"",
                                    @"lastError": error.length ? error : @"通知没发出",
                                    @"lastAttempt": NSDate.date,
                                }, nil);
                            }
                        }
                        if (claim >= 0) close(claim);
                    }
                }
            }
            if (config) {
                BOOL closeOn = [config[@"closeEnabled"] boolValue];
                NSDictionary *curState = [NSDictionary dictionaryWithContentsOfFile:BDSLaunchStatePath];
                NSDate *closeAt = [curState[@"closePlannedAt"] isKindOfClass:NSDate.class] ? curState[@"closePlannedAt"] : nil;
                if (!closeOn && closeAt) {
                    BDSUpdateLaunchState(^(NSMutableDictionary *s) {
                        BDSClearClosePlan(s);
                    });
                } else if (closeOn && closeAt && [NSDate.date compare:closeAt] != NSOrderedAscending) {
                    int claim = open("/var/mobile/Library/Preferences/com.codex.bdspoofer.launch.claim", O_CREAT | O_RDWR, 0666);
                    if (claim >= 0) flock(claim, LOCK_EX);
                    NSDictionary *latest = [NSDictionary dictionaryWithContentsOfFile:BDSLaunchStatePath];
                    NSDate *latestCloseAt = [latest[@"closePlannedAt"] isKindOfClass:NSDate.class] ? latest[@"closePlannedAt"] : nil;
                    NSString *closeToken = [latest[@"closeToken"] isKindOfClass:NSString.class] ? latest[@"closeToken"] : @"";
                    if (latestCloseAt && closeToken.length &&
                        [NSDate.date compare:latestCloseAt] != NSOrderedAscending &&
                        ![latest[@"closeTried"] isEqualToString:closeToken] &&
                        ![latest[@"lastCloseWindow"] isEqualToString:closeToken]) {
                        NSDate *posted = NSDate.date;
                        BOOL saved = BDSWriteLaunchState(@{
                            @"closeTried": closeToken,
                            @"closePosted": posted,
                            @"lastCloseText": @"正在关闭",
                        });
                        NSString *error = nil;
                        if (saved && !BDSPostClose(&error)) {
                            BDSWriteCloseState(posted, @{
                                @"closeTried": @"",
                                @"lastError": error.length ? error : @"关闭通知没发出",
                            }, nil);
                        }
                    }
                    if (claim >= 0) close(claim);
                }
            }
            sleep(5);
        }
    }
    return 0;
}
