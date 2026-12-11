#define main BDSManagerApplicationMain
#include "../CraneManager/BDSCraneManager.m"
#undef main
#include <assert.h>
static void unchangedOutside(NSDictionary *before, NSDictionary *after, NSSet *allowed) {
    for(NSString *key in before) if(![allowed containsObject:key]) assert([before[key] isEqual:after[key]]);
    for(NSString *key in after) if(![allowed containsObject:key]) assert([before[key] isEqual:after[key]]);
}
int main(int argc,char **argv) {
    @autoreleasepool {
        assert(argc==2);
        NSDictionary *defaults=[NSDictionary dictionaryWithContentsOfFile:@(argv[1])];assert(defaults.count>20);
        NSDictionary *newA=BDSMergedConfig(nil), *newB=BDSMergedConfig(nil);
        assert(![newA[@"idfv"] length] && ![newB[@"idfv"] length]);
        NSMutableDictionary *kept=[newA mutableCopy];
        kept[@"idfv"]=@"AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE";
        assert([BDSMergedConfig(kept)[@"idfv"] isEqual:kept[@"idfv"]]);
        NSDictionary *basicFresh=BDSCreateConfigForDevice(nil, BDSDeviceProfiles().firstObject, BDSRandomModeBasic, [NSSet set]);
        assert(![basicFresh[@"idfv"] length] && ![basicFresh[@"idfa"] length] && ![basicFresh[@"deviceID"] length] && ![basicFresh[@"cuid"] length] && ![basicFresh[@"utdid"] length]);
        assert(!basicFresh[@"configVersion"] && [basicFresh[@"spoofWiFi"] boolValue] && [basicFresh[@"enabled"] boolValue]);
        assert(![basicFresh[@"spoofKeychain"] boolValue] && [basicFresh[@"spoofBattery"] boolValue] && ![basicFresh[@"blockStatCashTelemetry"] boolValue]);
        assert([basicFresh[@"hwMachine"] isEqual:@"iPhone12,1"]);
        NSMutableDictionary *config=BDSMergedConfig(defaults);
        BDSSeedIdentityIfNeeded(config,YES);
        assert([config[@"configVersion"] integerValue]==189);
        assert(![config[@"blockStatCashTelemetry"] boolValue]);
        assert(![config[@"bypassJailbreakDetect"] boolValue]);  // 9.30-07 默认关闭
        for(NSString *key in BDSRegularKeys()) assert(![config[key] boolValue]);
        for(NSString *key in BDSRiskKeys()) assert(![config[key] boolValue]);
        NSString *retained=config[@"idfv"];config[@"idfa"]=@"";BDSSeedIdentityIfNeeded(config,NO);assert([retained isEqual:config[@"idfv"]]);assert([config[@"idfa"] length]>0);
        NSMutableSet *meta=[NSMutableSet setWithArray:@[@"managerGeneratedAt",@"managerProfileVersion",@"managerRandomMode",@"didRandomizeBasic",@"didRandomizeAdvanced",@"didRandomizeTargeted"]];
        NSMutableSet *advanced=[meta mutableCopy];[advanced addObjectsFromArray:@[@"idfa",@"idfv",@"deviceID",@"cuid",@"utdid"]];
        NSMutableSet *basic=[meta mutableCopy];[basic addObjectsFromArray:@[@"deviceProfileName",@"deviceModel",@"marketingModel",@"systemVersion",@"systemBuild",@"kernOSVersion",@"hwMachine",@"hwModel",@"memorySize",@"diskSize",@"deviceName",@"kernHostname",@"screenWidth",@"screenHeight",@"screenScale",@"nativeScreenWidth",@"nativeScreenHeight",@"bootTimeOffsetSeconds",@"carrierName",@"mcc",@"mnc",@"isoCountryCode",@"spoofBaiduTargeted",@"spoofScreen",@"diskFreePercent",@"wifiSSID",@"wifiBSSID"]];
        [basic addObjectsFromArray:BDSRegularKeys()];[basic addObjectsFromArray:BDSRiskKeys()];[basic addObjectsFromArray:BDSSelectedTargetKeys()];
        config[@"spoofBaiduTargeted"]=@YES;for(NSString *key in BDSTargetedKeys()) config[key]=@YES;
        config[@"spoofWiFi"]=@NO;config[@"spoofKeychain"]=@YES;
        for(int i=0;i<100;i++) {
            NSDictionary *next=BDSCreateRandomConfig(config,BDSRandomModeBasic,[NSSet set]);
            unchangedOutside(config,next,basic);
            NSArray *groups=BDSSettingGroups();
            for(NSDictionary *item in groups[0]) if(![item[@"off"] boolValue]) assert([next[item[@"key"]] boolValue]);
            for(NSUInteger n=0;n<3;n++) assert([next[groups[1][n][@"key"]] boolValue]);
            for(NSUInteger n=3;n<((NSArray *)groups[1]).count;n++) assert(![next[groups[1][n][@"key"]] boolValue]);
            for(NSUInteger n=0;n<12;n++) assert([next[groups[2][n][@"key"]] boolValue]);
            for(NSUInteger n=12;n<((NSArray *)groups[2]).count;n++) assert(![next[groups[2][n][@"key"]] boolValue]);
            assert([next[@"spoofBaiduTargeted"] boolValue]);
            assert([next[@"idfv"] isEqual:config[@"idfv"]]);
            assert(![next[@"hwMachine"] isEqual:config[@"hwMachine"]]);
            config=[next mutableCopy];
            next=BDSCreateRandomConfig(config,BDSRandomModeAdvanced,[NSSet set]);
            unchangedOutside(config,next,advanced);config=[next mutableCopy];
        }
        NSArray *groups=@[@[@"targetedSystemVersion",@"targetedSystemBuild"],@[@"targetedDeviceProfileName",@"targetedHwMachine",@"targetedHwModel"],@[@"targetedScreenWidth",@"targetedScreenHeight",@"targetedScreenScale",@"targetedNativeScreenWidth",@"targetedNativeScreenHeight",@"targetedScreenHwMachine"],@[@"targetedUASystemVersion",@"targetedUASystemBuild"],@[@"targetedPushDeviceProfileName",@"targetedPushHwMachine",@"targetedPushHwModel"]];
        for(NSUInteger mask=1;mask<32;mask++) {
            NSMutableSet *selection=[NSMutableSet set];NSMutableSet *allowed=[meta mutableCopy];
            [allowed addObjectsFromArray:BDSTargetedKeys()];[allowed addObjectsFromArray:@[@"spoofBaiduTargeted",@"targetedGeneratedAt"]];
            for(NSUInteger i=0;i<5;i++) if(mask&(1<<i)) { [selection addObject:BDSTargetedKeys()[i]];[allowed addObjectsFromArray:groups[i]]; }
            NSDictionary *next=BDSCreateRandomConfig(config,BDSRandomModeTargeted,selection);
            unchangedOutside(config,next,allowed);
            for(NSString *key in BDSTargetedKeys()) assert([next[key] boolValue]==[selection containsObject:key]);
        }
        assert(!BDSCreateRandomConfig(config,BDSRandomModeTargeted,[NSSet set]));
        BOOL sawSE2=NO;
        for(NSDictionary *device in BDSDeviceProfiles()) {
            if([device[@"machine"] isEqual:@"iPhone12,8"]) sawSE2=YES;
        }
        assert(sawSE2 && BDSDeviceProfiles().count==29);  // 池里保留 SE2 作为兼容记录
        // SE2 不参与随机抽取：跑 200 次一键基础，一次都不许抽到它
        for(int i=0;i<200;i++) {
            NSDictionary *picked=BDSCreateRandomConfig(defaults,BDSRandomModeBasic,[NSSet set]);
            assert(![picked[@"hwMachine"] isEqual:@"iPhone12,8"]);
            NSDictionary *pickedTargeted=BDSCreateRandomConfig(defaults,BDSRandomModeTargeted,[NSSet setWithObject:@"spoofBaiduTargetedModel"]);
            assert(![pickedTargeted[@"targetedHwMachine"] isEqual:@"iPhone12,8"]);
        }
        NSDictionary *se2=@{@"machine":@"iPhone12,8",@"minimumOS":@"15.0",@"maximumMajor":@26};
        NSDictionary *iphone8=@{@"machine":@"iPhone10,1",@"minimumOS":@"15.0",@"maximumMajor":@16};
        NSDictionary *iphoneXR=@{@"machine":@"iPhone11,8",@"minimumOS":@"15.0",@"maximumMajor":@18};
        assert(BDSVersionInRange(@"16.7.16", iphone8) && !BDSVersionInRange(@"16.7.16", iphoneXR) && !BDSVersionInRange(@"16.7.16", se2));
        assert(BDSVersionInRange(@"18.7.9", iphoneXR) && !BDSVersionInRange(@"18.7.9", se2) && !BDSVersionInRange(@"18.7.9", iphone8));
        assert(BDSVersionInRange(@"26.6", se2) && !BDSVersionInRange(@"26.6", iphoneXR) && !BDSVersionInRange(@"26.6", iphone8));
        for(NSDictionary *device in BDSDeviceProfiles()) {
            NSDictionary *generated=BDSCreateConfigForDevice(defaults,device,BDSRandomModeBasic,[NSSet set]);
            assert([generated[@"deviceProfileName"] isEqual:device[@"name"]]);
            assert([generated[@"hwMachine"] isEqual:device[@"machine"]]);
            assert([generated[@"hwModel"] isEqual:device[@"model"]]);
            assert([generated[@"screenWidth"] isEqual:device[@"width"]]);
            assert([generated[@"screenHeight"] isEqual:device[@"height"]]);
            NSString *ver=generated[@"systemVersion"];
            NSString *machine=device[@"machine"];
            if([ver hasPrefix:@"16.7.15"] || [ver hasPrefix:@"16.7.16"]) assert([machine hasPrefix:@"iPhone10,"]);
            if([ver hasPrefix:@"18.7.9"] || [ver hasPrefix:@"18.7.10"]) assert([machine hasPrefix:@"iPhone11,"]);
        }
        [config addEntriesFromDictionary:BDSSafeSwitchValues()];
        NSDictionary *reloaded=BDSMergedConfig(config);for(NSString *key in BDSSafeSwitchValues()) assert(![reloaded[key] boolValue]);
        NSMutableDictionary *unusedTarget=BDSMergedConfig(defaults);
        for(NSString *key in BDSSelectedTargetKeys()) unusedTarget[key]=@NO;
        unusedTarget[@"spoofBaiduTargeted"]=@NO; unusedTarget[@"targetedGeneratedAt"]=@0;
        NSDictionary *sparse=BDSConfigForPersistentStorage(unusedTarget);
        for(NSString *key in BDSTargetedStoredValueKeys()) assert(!sparse[key]);
        assert(!sparse[@"targetedGeneratedAt"]);
        NSData *sparseData=[NSPropertyListSerialization dataWithPropertyList:sparse format:NSPropertyListXMLFormat_v1_0 options:0 error:nil];
        assert(sparseData.length<4096);
        assert([BDSCleanContainerDisplayName(@"01（默认）", @"fallback") isEqualToString:@"01"]);
        assert([BDSCleanContainerDisplayName(@"默认", @"fallback") isEqualToString:@"默认"]);
        assert(BDSContainerHasDefaultMarker(@"01（默认）") && BDSContainerHasDefaultMarker(@"02(Default)"));
        assert(!BDSContainerHasDefaultMarker(@"默认") && !BDSContainerHasDefaultMarker(@"01") && !BDSContainerHasDefaultMarker(@"（默认）"));
        puts("PASS manager: per-mode random state, clean current label, sparse unused targeted values, synchronized device fields, SE2 kept in the pool but never drawn, safe restore");
    }
    return 0;
}
