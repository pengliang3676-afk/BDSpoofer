#import <Foundation/Foundation.h>
#include <assert.h>
#include <math.h>

static NSString *testPath;
static NSString *testConfigPath;
#define BDSLaunchStatePath testPath
#define BDSLaunchConfigFilePath testConfigPath
#import "../Shared/BDSLaunchState.h"

static NSDictionary *readState(void) {
    return [NSDictionary dictionaryWithContentsOfFile:testPath];
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc == 3) {
            testPath = @(argv[1]);
            NSString *key = @(argv[2]);
            for (int i = 0; i < 40; i++) {
                assert(BDSUpdateLaunchState(^(NSMutableDictionary *state) {
                    state[key] = @([state[key] intValue] + 1);
                }));
            }
            return 0;
        }
        NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
        NSFileManager *fm = NSFileManager.defaultManager;
        assert([fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil]);
        testPath = [dir stringByAppendingPathComponent:@"state.plist"];
        testConfigPath = [dir stringByAppendingPathComponent:@"config.plist"];
        NSArray *old = @[@"a", @"b", @"c", @"d", @"e", @"f"];
        assert([@{@"launches": old} writeToFile:testPath atomically:YES]);
        assert(BDSRecentLaunches(readState()).count == 5);
        NSDate *posted = [NSDate dateWithTimeIntervalSinceReferenceDate:800000000.125];
        NSDate *opened = [posted dateByAddingTimeInterval:70];
        assert(BDSWriteLaunchState(@{@"wakeTried": @"plan-1", @"wakePosted": posted}));
        assert([readState()[@"launches"] count] == 5);
        assert(BDSWriteWakeState(posted, @{@"wakeOpenText": @"没开"}, nil));
        assert([readState()[@"launches"][0] isEqual:@"a"]);
        assert(!readState()[@"lastLaunch"]);

        // 三个独立进程同时更新同一文件，另一路反复提交同一个成功结果。
        NSMutableArray<NSTask *> *writers = [NSMutableArray array];
        for (NSString *key in @[@"manager", @"daemon", @"wake"]) {
            NSTask *child = [NSTask new];
            child.executableURL = [NSURL fileURLWithPath:@(argv[0])];
            child.arguments = @[testPath, key];
            assert([child launchAndReturnError:nil]);
            [writers addObject:child];
        }
        for (int i = 0; i < 40; i++) {
            assert(BDSWriteWakeState(posted, @{@"wakeOpenText": @"开了"}, opened));
        }
        for (NSTask *child in writers) {
            [child waitUntilExit];
            assert(child.terminationStatus == 0);
        }
        NSDictionary *state = readState();
        for (NSString *key in @[@"manager", @"daemon", @"wake"]) assert([state[key] intValue] == 40);
        NSArray *expected = @[BDSLaunchClockText(opened), @"a", @"b", @"c", @"d"];
        assert([state[@"launches"] isEqual:expected]);
        assert([state[@"lastLaunch"] isEqual:opened]);
        assert([state[@"lastWindow"] isEqual:@"plan-1"]);

        assert(BDSWriteLaunchState(@{@"wakePosted": opened, @"wakeTried": @"plan-2", @"wakeOpenText": @"等待"}));
        assert(BDSWriteWakeState(posted, @{@"wakeOpenText": @"开了"}, opened));
        assert([readState()[@"wakeOpenText"] isEqual:@"等待"]);
        assert([readState()[@"launches"] isEqual:expected]);
        NSDate *next = [opened dateByAddingTimeInterval:60];
        assert(BDSUpdateLaunchState(^(NSMutableDictionary *latest) {
            BDSAppendLaunch(latest, @"plan-2", next);
        }));
        expected = @[BDSLaunchClockText(next), BDSLaunchClockText(opened), @"a", @"b", @"c"];
        assert([readState()[@"launches"] isEqual:expected]);

        // 自动关闭与锁屏倒计时测试：仅在 closeEnabled 开启时从定时启动时刻开始随机计时，关了后清倒计时并记「关了」。
        NSDictionary *closeCfg = @{@"closeEnabled": @YES, @"closeMinMinutes": @120, @"closeMaxMinutes": @180};
        assert([closeCfg writeToFile:testConfigPath atomically:YES]);
        NSDate *opened3 = [next dateByAddingTimeInterval:120];
        assert(BDSUpdateLaunchState(^(NSMutableDictionary *latest) {
            BDSAppendLaunch(latest, @"plan-3", opened3);
        }));
        NSDictionary *armedState = readState();
        NSDate *closeAt = armedState[@"closePlannedAt"];
        NSInteger closeMins = [armedState[@"closeDurationMinutes"] integerValue];
        NSString *closeTok = armedState[@"closeToken"];
        assert([closeAt isKindOfClass:NSDate.class]);
        assert(closeMins >= 120 && closeMins <= 180);
        assert(closeTok.length > 0);
        assert((NSInteger)llround([closeAt timeIntervalSinceDate:opened3]) == closeMins * 60);

        NSDate *closePosted = [closeAt dateByAddingTimeInterval:2];
        NSDate *stalePosted = [closeAt dateByAddingTimeInterval:1];
        NSDate *closedAt = [closePosted dateByAddingTimeInterval:2];
        assert(BDSWriteLaunchState(@{@"closeTried": closeTok, @"closePosted": closePosted}));
        assert(BDSWriteCloseState(stalePosted, @{@"lastCloseText": @"错"}, closedAt));
        assert(readState()[@"closePlannedAt"] != nil);
        assert(BDSWriteCloseState(closePosted, @{@"lastCloseText": @"关了"}, closedAt));
        NSDictionary *closedState = readState();
        assert(closedState[@"closePlannedAt"] == nil);
        assert([closedState[@"lastCloseWindow"] isEqualToString:closeTok]);
        assert([closedState[@"launches"][0] isEqualToString:[BDSLaunchClockText(closedAt) stringByAppendingString:@" 关了"]]);
        assert([closedState[@"launches"] count] == 5);

        assert([fm removeItemAtPath:dir error:nil]);
        puts("PASS launch history: latest 5, success only, deduplication, stale callbacks, concurrent writers, auto-close");
    }
    return 0;
}
