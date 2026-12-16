#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <spawn.h>
#import <sys/wait.h>
#import <unistd.h>

// 12.16.03：管理器关掉之后，仍按设定的时间范围打开百度极速。
// 屏幕会亮。只打开当前容器里的极速，到结束时间不关 App。

extern char **environ;

static NSString * const BDSLaunchBundleID = @"com.baidu.BaiduMobileInfo";
static NSString * const BDSLaunchConfigPath = @"/var/mobile/Library/Preferences/com.codex.bdspoofer.launch.plist";
static NSString * const BDSLaunchStatePath = @"/var/mobile/Library/Preferences/com.codex.bdspoofer.launch.state.plist";

static NSInteger BDSInt(NSDictionary *dict, NSString *key, NSInteger fallback) {
    id value = dict[key];
    if ([value respondsToSelector:@selector(integerValue)]) return [value integerValue];
    return fallback;
}

static BOOL BDSLaunchBaidu(void) {
    void *handle = dlopen("/System/Library/PrivateFrameworks/SpringBoardServices.framework/SpringBoardServices", RTLD_NOW);
    if (handle) {
        int (*launch)(CFStringRef, Boolean) = dlsym(handle, "SBSLaunchApplicationWithIdentifier");
        if (launch && launch((__bridge CFStringRef)BDSLaunchBundleID, false) == 0) return YES;
    }
    const char *tools[] = {"/var/jb/usr/bin/uiopen", "/usr/bin/uiopen", NULL};
    for (int i = 0; tools[i]; i++) {
        if (access(tools[i], X_OK) != 0) continue;
        pid_t pid = 0;
        char *argv[] = {(char *)tools[i], "--bundleid", (char *)BDSLaunchBundleID.UTF8String, NULL};
        if (posix_spawn(&pid, tools[i], NULL, NULL, argv, environ) != 0) continue;
        int status = 0;
        waitpid(pid, &status, 0);
        if (WIFEXITED(status) && WEXITSTATUS(status) == 0) return YES;
    }
    return NO;
}

static NSString *BDSWindowKey(NSDate *now, NSInteger start, NSInteger end) {
    NSCalendar *calendar = NSCalendar.currentCalendar;
    NSDateComponents *parts = [calendar components:NSCalendarUnitYear|NSCalendarUnitMonth|NSCalendarUnitDay|NSCalendarUnitHour|NSCalendarUnitMinute fromDate:now];
    NSInteger minute = parts.hour * 60 + parts.minute;
    BOOL overnight = start > end;
    BOOL inside = overnight ? (minute >= start || minute < end) : (minute >= start && minute < end);
    if (!inside || start == end) return nil;
    NSDate *anchor = now;
    if (overnight && minute < end) {
        anchor = [calendar dateByAddingUnit:NSCalendarUnitDay value:-1 toDate:now options:0];
        parts = [calendar components:NSCalendarUnitYear|NSCalendarUnitMonth|NSCalendarUnitDay fromDate:anchor];
    }
    return [NSString stringWithFormat:@"%04ld-%02ld-%02ld", (long)parts.year, (long)parts.month, (long)parts.day];
}

int main(int argc, char *argv[]) {
    @autoreleasepool {
        (void)argc; (void)argv;
        while (1) {
            NSDictionary *config = [NSDictionary dictionaryWithContentsOfFile:BDSLaunchConfigPath];
            if ([config[@"enabled"] boolValue]) {
                NSInteger start = BDSInt(config, @"startHour", 9) * 60 + BDSInt(config, @"startMinute", 0);
                NSInteger end = BDSInt(config, @"endHour", 12) * 60 + BDSInt(config, @"endMinute", 0);
                NSString *window = BDSWindowKey(NSDate.date, start, end);
                if (window.length) {
                    NSDictionary *state = [NSDictionary dictionaryWithContentsOfFile:BDSLaunchStatePath];
                    if (![state[@"lastWindow"] isEqualToString:window]) {
                        if (BDSLaunchBaidu()) {
                            [@{@"lastWindow": window, @"lastLaunch": NSDate.date} writeToFile:BDSLaunchStatePath atomically:YES];
                        }
                    }
                }
            }
            sleep(15);
        }
    }
    return 0;
}
