#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <spawn.h>
#import <sys/stat.h>
#import <sys/wait.h>
#import <unistd.h>

// 12.16.04：安装后由 launchd 拉起。到点用手机用户执行 uiopen，屏幕会亮。
// 只打开当前容器里的极速，到结束时间不关 App。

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
        if (!setPersona || !setUid || !setGid ||
            setPersona(&attr, 99, 1) != 0 || setUid(&attr, 501) != 0 || setGid(&attr, 501) != 0) {
            posix_spawnattr_destroy(&attr);
            return -1;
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

static BOOL BDSLaunchBaidu(NSString **errorOut) {
    const char *bundle = BDSLaunchBundleID.UTF8String;
    const char *tools[] = {"/var/jb/usr/bin/uiopen", "/usr/bin/uiopen", NULL};
    int lastStatus = -1;
    BOOL foundTool = NO;
    for (int i = 0; tools[i]; i++) {
        if (access(tools[i], X_OK) != 0) continue;
        foundTool = YES;
        char *bundleArgs[] = {(char *)tools[i], "--bundleid", (char *)bundle, NULL};
        lastStatus = BDSSpawn(tools[i], bundleArgs, YES);
        if (lastStatus == 0) return YES;
        char *plainArgs[] = {(char *)tools[i], (char *)bundle, NULL};
        lastStatus = BDSSpawn(tools[i], plainArgs, YES);
        if (lastStatus == 0) return YES;
    }
    const char *launchers[] = {"/var/jb/usr/bin/launchctl", "/var/jb/bin/launchctl", "/sbin/launchctl", "/bin/launchctl", NULL};
    for (int i = 0; launchers[i] && foundTool; i++) {
        if (access(launchers[i], X_OK) != 0) continue;
        char *args[] = {(char *)launchers[i], "asuser", "501", "/var/jb/usr/bin/uiopen", "--bundleid", (char *)bundle, NULL};
        if (access("/var/jb/usr/bin/uiopen", X_OK) != 0) args[3] = "/usr/bin/uiopen";
        lastStatus = BDSSpawn(launchers[i], args, NO);
        if (lastStatus == 0) return YES;
    }
    void *handle = dlopen("/System/Library/PrivateFrameworks/SpringBoardServices.framework/SpringBoardServices", RTLD_NOW);
    if (handle) {
        int (*launch)(CFStringRef, Boolean) = dlsym(handle, "SBSLaunchApplicationWithIdentifier");
        if (launch && launch((__bridge CFStringRef)BDSLaunchBundleID, false) == 0) return YES;
    }
    if (errorOut) {
        *errorOut = foundTool
            ? [NSString stringWithFormat:@"到点了，打开命令退出码 %d", lastStatus]
            : @"到点了，手机上没有 uiopen";
    }
    return NO;
}

static NSString *BDSWindowKey(NSDate *now, NSInteger start, NSInteger end) {
    NSCalendar *calendar = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    calendar.timeZone = NSTimeZone.systemTimeZone;
    NSDateComponents *parts = [calendar components:NSCalendarUnitYear|NSCalendarUnitMonth|NSCalendarUnitDay|NSCalendarUnitHour|NSCalendarUnitMinute fromDate:now];
    NSInteger minute = parts.hour * 60 + parts.minute;
    BOOL overnight = start > end;
    BOOL inside = overnight ? (minute >= start || minute < end) : (minute >= start && minute < end);
    if (!inside || start == end) return nil;
    if (overnight && minute < end) {
        NSDate *anchor = [calendar dateByAddingUnit:NSCalendarUnitDay value:-1 toDate:now options:0];
        parts = [calendar components:NSCalendarUnitYear|NSCalendarUnitMonth|NSCalendarUnitDay fromDate:anchor];
    }
    return [NSString stringWithFormat:@"%04ld-%02ld-%02ld", (long)parts.year, (long)parts.month, (long)parts.day];
}

int main(int argc, char *argv[]) {
    @autoreleasepool {
        (void)argc; (void)argv;
        [NSTimeZone resetSystemTimeZone];
        while (1) {
            BDSNoteState(@{@"heartbeat": NSDate.date});
            NSDictionary *config = [NSDictionary dictionaryWithContentsOfFile:BDSLaunchConfigPath];
            if ([config[@"enabled"] boolValue]) {
                NSInteger start = BDSInt(config, @"startHour", 9) * 60 + BDSInt(config, @"startMinute", 0);
                NSInteger end = BDSInt(config, @"endHour", 12) * 60 + BDSInt(config, @"endMinute", 0);
                NSString *window = BDSWindowKey(NSDate.date, start, end);
                if (window.length) {
                    NSDictionary *state = [NSDictionary dictionaryWithContentsOfFile:BDSLaunchStatePath];
                    if (![state[@"lastWindow"] isEqualToString:window]) {
                        NSString *error = nil;
                        if (BDSLaunchBaidu(&error)) {
                            BDSNoteState(@{@"lastWindow": window, @"lastLaunch": NSDate.date, @"lastError": @""});
                        } else if (error.length) {
                            BDSNoteState(@{@"lastError": error, @"lastAttempt": NSDate.date});
                        }
                    }
                }
            }
            sleep(5);
        }
    }
    return 0;
}
