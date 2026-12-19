#pragma once
#import <Foundation/Foundation.h>
#import <errno.h>
#import <fcntl.h>
#import <stdlib.h>
#import <sys/file.h>
#import <sys/stat.h>
#import <unistd.h>

#ifndef BDSLaunchStatePath
static NSString * const BDSLaunchStatePath = @"/var/mobile/Library/Preferences/com.codex.bdspoofer.launch.state.plist";
#endif

#ifndef BDSLaunchConfigFilePath
static NSString * const BDSLaunchConfigFilePath = @"/var/mobile/Library/Preferences/com.codex.bdspoofer.launch.plist";
#endif

// 旧版本最多存 30 条。首次读取就按新上限显示，下次写入时同步裁剪。
static inline NSArray<NSString *> *BDSRecentLaunches(NSDictionary *state) {
    if (![state[@"launches"] isKindOfClass:NSArray.class]) return @[];
    NSMutableArray *recent = [NSMutableArray array];
    for (id line in state[@"launches"]) {
        if (![line isKindOfClass:NSString.class] || ![line length]) continue;
        [recent addObject:line];
        if (recent.count == 5) break;
    }
    return recent;
}

// 原子写会替换 plist 本身。用独立的锁文件保护整个读、改、写过程。
// 锁内只改状态，不等待启动、通知或主线程。
static inline BOOL BDSUpdateLaunchState(void (^update)(NSMutableDictionary *)) {
    NSString *lockPath = [BDSLaunchStatePath stringByAppendingString:@".lock"];
    int fd = open(lockPath.fileSystemRepresentation, O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0600);
    if (fd < 0) return NO;
    @try {
        // 后台可能以 root 首次创建锁，管理器和亮屏包以 mobile 运行。
        if (geteuid() == 0) {
            struct stat st;
            if (fstat(fd, &st) || !S_ISREG(st.st_mode) || st.st_nlink != 1) return NO;
            if (st.st_uid == 0 && fchown(fd, 501, 501) != 0) return NO;
        }
        while (flock(fd, LOCK_EX) != 0) {
            if (errno != EINTR) return NO;
        }
        NSMutableDictionary *state = [NSMutableDictionary dictionaryWithContentsOfFile:BDSLaunchStatePath];
        if (!state) {
            // 读取失败时不能用空字典覆盖已有历史。
            struct stat st;
            if (lstat(BDSLaunchStatePath.fileSystemRepresentation, &st) == 0 || errno != ENOENT) return NO;
            state = [NSMutableDictionary dictionary];
        }
        update(state);
        if (state[@"launches"]) state[@"launches"] = BDSRecentLaunches(state);
        // 二进制 plist 保留 wakePosted 的秒以下精度，写回后仍能匹配同一次通知。
        NSData *data = [NSPropertyListSerialization dataWithPropertyList:state
            format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
        if (![data writeToFile:BDSLaunchStatePath atomically:YES]) return NO;
        if (geteuid() == 0 && lchown(BDSLaunchStatePath.fileSystemRepresentation, 501, 501) != 0) return NO;
        return YES;
    } @finally {
        close(fd);
    }
}

static inline BOOL BDSWriteLaunchState(NSDictionary *patch) {
    return BDSUpdateLaunchState(^(NSMutableDictionary *state) {
        [state addEntriesFromDictionary:patch];
    });
}

static inline NSString *BDSLaunchClockText(NSDate *date) {
    NSCalendar *calendar = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    calendar.timeZone = NSTimeZone.systemTimeZone;
    NSDateComponents *parts = [calendar components:NSCalendarUnitYear|NSCalendarUnitMonth|NSCalendarUnitDay|NSCalendarUnitHour|NSCalendarUnitMinute fromDate:date];
    return [NSString stringWithFormat:@"%ld年%02ld月%02ld日 %02ld时%02ld分",
            (long)parts.year, (long)parts.month, (long)parts.day, (long)parts.hour, (long)parts.minute];
}

static inline void BDSClearClosePlan(NSMutableDictionary *state) {
    [state removeObjectsForKeys:@[@"closePlannedAt", @"closeDurationMinutes", @"closeToken", @"closeTried", @"closePosted"]];
}

// 仅在定时启动成功打开极速后，按当前「运行时长」配置随机安排一次自动关闭与锁屏。
static inline void BDSArmCloseIfNeeded(NSMutableDictionary *state, NSString *launchToken, NSDate *openedAt) {
    NSDictionary *cfg = [NSDictionary dictionaryWithContentsOfFile:BDSLaunchConfigFilePath];
    if (![cfg isKindOfClass:NSDictionary.class] || ![cfg[@"closeEnabled"] boolValue]) {
        BDSClearClosePlan(state);
        return;
    }
    NSInteger minM = [cfg[@"closeMinMinutes"] respondsToSelector:@selector(integerValue)] ? [cfg[@"closeMinMinutes"] integerValue] : 120;
    NSInteger maxM = [cfg[@"closeMaxMinutes"] respondsToSelector:@selector(integerValue)] ? [cfg[@"closeMaxMinutes"] integerValue] : 180;
    if (minM < 1) minM = 1;
    if (minM > 1440) minM = 1440;
    if (maxM < minM) maxM = minM;
    if (maxM > 1440) maxM = 1440;
    NSInteger span = maxM - minM + 1;
    NSInteger mins = minM + (NSInteger)arc4random_uniform((uint32_t)span);
    NSDate *closeAt = [openedAt dateByAddingTimeInterval:(NSTimeInterval)mins * 60.0];
    state[@"closePlannedAt"] = closeAt;
    state[@"closeDurationMinutes"] = @(mins);
    state[@"closeToken"] = [NSString stringWithFormat:@"%@|%lld", launchToken ?: @"", (long long)[closeAt timeIntervalSince1970]];
    [state removeObjectsForKeys:@[@"closeTried", @"closePosted", @"lastCloseText"]];
}

// 仅在启动返回成功时、在 BDSUpdateLaunchState 锁内调用。计划时间用于去重，显示实际时间。
static inline void BDSAppendLaunch(NSMutableDictionary *state, NSString *token, NSDate *when) {
    if (![token isKindOfClass:NSString.class] || !token.length || [token isEqual:state[@"lastWindow"]]) return;
    NSMutableArray *log = [state[@"launches"] isKindOfClass:NSArray.class]
        ? [state[@"launches"] mutableCopy] : [NSMutableArray array];
    [log insertObject:BDSLaunchClockText(when) atIndex:0];
    state[@"launches"] = log;
    state[@"lastWindow"] = token;
    state[@"lastLaunch"] = when;
    state[@"lastError"] = @"";
    BDSArmCloseIfNeeded(state, token, when);
}

static inline void BDSAppendClose(NSMutableDictionary *state, NSString *token, NSDate *when) {
    if (![token isKindOfClass:NSString.class] || !token.length || [token isEqual:state[@"lastCloseWindow"]]) return;
    NSMutableArray *log = [state[@"launches"] isKindOfClass:NSArray.class]
        ? [state[@"launches"] mutableCopy] : [NSMutableArray array];
    [log insertObject:[BDSLaunchClockText(when) stringByAppendingString:@" 关了"] atIndex:0];
    state[@"launches"] = log;
    state[@"lastCloseWindow"] = token;
    state[@"lastClose"] = when;
    state[@"lastCloseText"] = @"关了";
    BDSClearClosePlan(state);
}

static inline BOOL BDSWriteWakeState(NSDate *posted, NSDictionary *patch, NSDate *openedAt) {
    return BDSUpdateLaunchState(^(NSMutableDictionary *state) {
        // 保存新计划会清掉 wakePosted，旧回调不能把结果记到新计划上。
        if (!posted || ![posted isEqual:state[@"wakePosted"]]) return;
        [state addEntriesFromDictionary:patch];
        if (openedAt) BDSAppendLaunch(state, state[@"wakeTried"], openedAt);
    });
}

static inline BOOL BDSWriteCloseState(NSDate *posted, NSDictionary *patch, NSDate *closedAt) {
    return BDSUpdateLaunchState(^(NSMutableDictionary *state) {
        if (!posted || ![posted isEqual:state[@"closePosted"]]) return;
        [state addEntriesFromDictionary:patch];
        if (closedAt) BDSAppendClose(state, state[@"closeTried"], closedAt);
    });
}
