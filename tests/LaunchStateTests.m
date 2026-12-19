#import <Foundation/Foundation.h>
#include <assert.h>

static NSString *testPath;
#define BDSLaunchStatePath testPath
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
        assert([fm removeItemAtPath:dir error:nil]);
        puts("PASS launch history: latest 5, success only, deduplication, stale callbacks, concurrent writers");
    }
    return 0;
}
