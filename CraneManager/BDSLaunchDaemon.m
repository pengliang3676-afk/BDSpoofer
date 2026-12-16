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
#import <mach/mach_time.h>

// 12.17.01：先单独发 HOME 点亮屏幕，再按包名打开。两步分开。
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
static NSString * const BDSLaunchStatePath = @"/var/mobile/Library/Preferences/com.codex.bdspoofer.launch.state.plist";

static NSInteger BDSInt(NSDictionary *dict, NSString *key, NSInteger fallback) {
    id value = dict[key];
    if ([value respondsToSelector:@selector(integerValue)]) return [value integerValue];
    return fallback;
}

static void BDSNoteState(NSDictionary *patch) {
    NSMutableDictionary *state = [[NSDictionary dictionaryWithContentsOfFile:BDSLaunchStatePath] mutableCopy];
    if (![state isKindOfClass:NSMutableDictionary.class]) state = [NSMutableDictionary dictionary];
    [state addEntriesFromDictionary:patch];
    [state writeToFile:BDSLaunchStatePath atomically:YES];
    const char *path = BDSLaunchStatePath.fileSystemRepresentation;
    chmod(path, 0666);
    chown(path, 501, 501);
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

static void BDSSendHomeButton(void) {
    BDSWakeScreen();
    void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW);
    if (!iokit) return;
    typedef void *EventRef;
    typedef void *ClientRef;
    EventRef (*createKey)(CFAllocatorRef, uint64_t, uint32_t, uint32_t, Boolean, uint32_t) =
        dlsym(iokit, "IOHIDEventCreateKeyboardEvent");
    ClientRef (*createClient)(CFAllocatorRef) = dlsym(iokit, "IOHIDEventSystemClientCreate");
    void (*dispatchEvent)(ClientRef, EventRef) = dlsym(iokit, "IOHIDEventSystemClientDispatchEvent");
    void (*setSender)(EventRef, uint64_t) = dlsym(iokit, "IOHIDEventSetSenderID");
    if (!createKey || !createClient || !dispatchEvent) return;
    ClientRef client = createClient(kCFAllocatorDefault);
    if (!client) return;
    uint32_t usages[] = {0x40, 0x223};
    for (int i = 0; i < 2; i++) {
        uint64_t now = mach_absolute_time();
        EventRef down = createKey(kCFAllocatorDefault, now, 0x0C, usages[i], true, 0);
        EventRef up = createKey(kCFAllocatorDefault, now, 0x0C, usages[i], false, 0);
        if (setSender && down) setSender(down, 0x8000000817319372ULL);
        if (setSender && up) setSender(up, 0x8000000817319372ULL);
        if (down) {
            dispatchEvent(client, down);
            CFRelease(down);
        }
        usleep(40000);
        if (up) {
            dispatchEvent(client, up);
            CFRelease(up);
        }
        usleep(40000);
    }
    CFRelease(client);
}

static int BDSRunAsMobile(NSString *flag) {
    NSString *selfPath = BDSSelfPath();
    if (!selfPath.length || !flag.length) return -1;
    NSString *root = selfPath.stringByDeletingLastPathComponent.stringByDeletingLastPathComponent.stringByDeletingLastPathComponent;
    NSArray<NSString *> *launchers = @[
        [root stringByAppendingPathComponent:@"usr/bin/launchctl"],
        [root stringByAppendingPathComponent:@"bin/launchctl"],
        @"/var/jb/usr/bin/launchctl",
        @"/var/jb/bin/launchctl",
        @"/sbin/launchctl",
        @"/bin/launchctl",
    ];
    for (NSString *launcher in launchers) {
        if (access(launcher.fileSystemRepresentation, X_OK) != 0) continue;
        char *args[] = {
            (char *)launcher.fileSystemRepresentation, "asuser", "501",
            (char *)selfPath.fileSystemRepresentation, (char *)flag.UTF8String, NULL
        };
        return BDSSpawn(launcher.fileSystemRepresentation, args, NO);
    }
    return -1;
}

static int BDSOpenBaiduHere(void) {
    void *springboard = dlopen("/System/Library/PrivateFrameworks/SpringBoardServices.framework/SpringBoardServices", RTLD_NOW);
    if (springboard) {
        int (*launch)(CFStringRef, Boolean) = dlsym(springboard, "SBSLaunchApplicationWithIdentifier");
        if (launch && launch((__bridge CFStringRef)BDSLaunchBundleID, false) == 0) return 0;
    }
    dlopen("/System/Library/Frameworks/CoreServices.framework/CoreServices", RTLD_NOW);
    Class cls = NSClassFromString(@"LSApplicationWorkspace");
    id workspace = (cls && [cls respondsToSelector:@selector(defaultWorkspace)]) ? [cls performSelector:@selector(defaultWorkspace)] : nil;
    if (BDSCallWorkspaceBool(workspace, @selector(openApplicationWithBundleID:), BDSLaunchBundleID)) return 0;
    return 1;
}

static BOOL BDSLaunchBaidu(NSString **errorOut) {
    int homeStatus = 0;
    if (geteuid() == 0) {
        homeStatus = BDSRunAsMobile(@"--home-only");
        usleep(1000000);
    } else {
        BDSSendHomeButton();
    }
    if (BDSOpenBaiduHere() == 0) return YES;
    if (errorOut) {
        *errorOut = homeStatus == 0
            ? @"没打开，包名打开没被系统收下"
            : [NSString stringWithFormat:@"没打开，HOME退出码 %d", homeStatus];
    }
    return NO;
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
        for (int i = 1; i < argc; i++) {
            if (strcmp(argv[i], "--home-only") == 0) {
                BDSSendHomeButton();
                return 0;
            }
        }
        signal(SIGHUP, SIG_IGN);
        int lockfd = open("/var/mobile/Library/Preferences/com.codex.bdspoofer.launch.lock", O_CREAT | O_RDWR, 0666);
        if (lockfd >= 0 && flock(lockfd, LOCK_EX | LOCK_NB) != 0) {
            BDSNoteState(@{@"startDetail": @"后台锁被占着"});
            return 0;
        }
        [NSTimeZone resetSystemTimeZone];
        while (1) {
            BDSNoteState(@{@"heartbeat": NSDate.date, @"daemonHeartbeat": NSDate.date});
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
                        if (![state[@"lastWindow"] isEqualToString:token]) {
                            NSString *error = nil;
                            if (BDSLaunchBaidu(&error)) {
                                NSMutableArray *log = [[state[@"launches"] isKindOfClass:NSArray.class] ? state[@"launches"] : @[] mutableCopy];
                                [log insertObject:BDSClockText(NSDate.date) atIndex:0];
                                if (log.count > 30) [log removeObjectsInRange:NSMakeRange(30, log.count - 30)];
                                BDSNoteState(@{@"lastWindow": token, @"lastLaunch": NSDate.date, @"lastError": @"", @"launches": log});
                            } else if (error.length) {
                                BDSNoteState(@{@"lastError": error, @"lastAttempt": NSDate.date});
                            }
                        }
                        if (claim >= 0) close(claim);
                    }
                }
            }
            sleep(5);
        }
    }
    return 0;
}
