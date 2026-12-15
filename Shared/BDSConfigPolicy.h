#import <Foundation/Foundation.h>

// ============================================================================
//  BDSConfigPolicy.h —— 配置策略与六级分类总表
//  --------------------------------------------------------------------------
//  目录：
//    一、六级分类总表（基础 / 中级 / 高级 / 王级 / 神级 / 禁区）
//    二、底层开关集合、CUID 子项、持久化与恢复安全策略
//    三、随机生成器（Wi-Fi SSID/BSSID、磁盘剩余比例、真人风格设备名）
// ============================================================================

#pragma mark - 一、六级分类总表（UI 展示、自检与代码分区统一口径）

// 供 UI 展示与自检使用的六级结构；总一键开关不再按界面下标截取，彻底与 UI 排序解耦。
static NSArray<NSDictionary *> *BDSTierDefinitions(void) {
    static NSArray<NSDictionary *> *tiers;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        tiers = @[
            @{
                @"id": @"basic", @"num": @"一", @"name": @"基础",
                @"subtitle": @"设备外观与常规系统信息", @"risk": @NO,
                @"items": @[
                    @{@"key": @"enabled", @"name": @"基础功能总开关", @"note": @"系统版本、机型名称、主机名总控"},
                    @{@"key": @"spoofProcessHardware", @"name": @"主机名与内存参数", @"note": @"NSProcessInfo 内存与主机名"},
                    @{@"key": @"spoofLocale", @"name": @"语言、地区与时区", @"note": @"固定内地 Asia/Shanghai (UTC+8)"},
                    @{@"key": @"spoofCarrier", @"name": @"运营商与蜂窝制式", @"note": @"跟随真卡，无信号时按机型补 4G/5G"},
                    @{@"key": @"spoofStorage", @"name": @"存储容量参数", @"note": @"NSFileManager 磁盘总容量与剩余空间"},
                ],
            },
            @{
                @"id": @"medium", @"num": @"二", @"name": @"中级",
                @"subtitle": @"网络环境、开机时长与电池状态", @"risk": @NO,
                @"items": @[
                    @{@"key": @"spoofWiFi", @"name": @"Wi-Fi 名称与路由器 MAC", @"note": @"成套家用路由名与对应厂商 OUI"},
                    @{@"key": @"spoofLocalIP", @"name": @"本地内网 IP", @"note": @"en0 IPv4 与 getsockname 私网统一"},
                    @{@"key": @"spoofProxyDetection", @"name": @"代理 / VPN 检测隐藏", @"note": @"默认常开，隐藏 utun 与系统代理"},
                    @{@"key": @"spoofBootTime", @"name": @"启动时间 / 运行时长", @"note": @"kern.boottime 与 systemUptime 两条路同步"},
                    @{@"key": @"spoofBattery", @"name": @"电池电量与未充电状态", @"note": @"每天首次抽 40%~90%，当天最低 25%"},
                    @{@"key": @"spoofMotionSensors", @"name": @"传感器拟人微晃", @"note": @"64位连续姿态/陀螺仪/地磁防重复，不触发摇一摇"},
                    @{@"key": @"spoofAudioBrightness", @"name": @"音量与屏幕亮度伪装", @"note": @"64位连续只读伪装+昼夜微调，物理保持静音最暗"},
                ],
            },
            @{
                @"id": @"advanced", @"num": @"三", @"name": @"高级",
                @"subtitle": @"C 层硬件内核对齐 & 隐私沙盒防护", @"risk": @NO,
                @"items": @[
                    @{@"key": @"spoofSysctl", @"name": @"系统硬件与内核对齐", @"note": @"sysctl / uname / MobileGestalt 硬件对齐"},
                    @{@"key": @"spoofCPU", @"name": @"CPU 核数与芯片族", @"note": @"hw.ncpu / hw.physicalcpu / hw.cpufamily"},
                    @{@"key": @"spoofStatfs", @"name": @"磁盘剩余空间（C 层）", @"note": @"statfs / statvfs 同步基础容量比例"},
                    @{@"key": @"spoofDlopen", @"name": @"dlopen 反检测", @"note": @"拦截可疑越狱动态库探测"},
                    @{@"key": @"spoofPasteboard", @"name": @"剪贴板保护", @"note": @"后台静默读取通用剪贴板返回空"},
                    @{@"key": @"spoofLocation", @"name": @"定位保护", @"note": @"返回未开启定位与拒绝授权"},
                    @{@"key": @"spoofUbiquity", @"name": @"iCloud 容器隔离", @"note": @"隔离百度相关 Ubiquity 容器"},
                    @{@"key": @"spoofPrivacyPermissions", @"name": @"通讯录与日历保护", @"note": @"权限查询返回拒绝（不动相机相册）"},
                ],
            },
            @{
                @"id": @"king", @"num": @"四", @"name": @"王级",
                @"subtitle": @"长期身份（IDFA / IDFV）& 百度定向指纹", @"risk": @NO,
                @"items": @[
                    @{@"key": @"spoofAdvertisingIdentifiers", @"name": @"广告标识（IDFA）", @"note": @"跟随真实 ATT 授权状态，已授权时给随机 UUID"},
                    @{@"key": @"spoofBaiduSDK", @"name": @"百度身份与登录建档（IDFV / di）", @"note": @"UIDevice/BDP IDFV 与 Passport 登录建档"},
                    @{@"key": @"spoofBaiduTargetedScreen", @"name": @"定向 · 屏幕参数", @"note": @"只改百度侧屏幕信息，不改真机界面；总一键默认开", @"targeted": @YES},
                    @{@"key": @"spoofBaiduTargetedUA", @"name": @"定向 · 网页系统号（UA）", @"note": @"同步 UA 的 CPU 段与 P2 段系统号；总一键默认开", @"targeted": @YES},
                ],
            },
            @{
                @"id": @"god", @"num": @"五", @"name": @"神级",
                @"subtitle": @"CUID 五件套容器隔离 & 核心上报拦截", @"risk": @NO,
                @"items": @[
                    @{@"key": @"cuidIsolation", @"name": @"设备标识(CUID)隔离总开关", @"off": @YES, @"note": @"管理器总一键自动开+删锁；插件总一键不动"},
                    @{@"key": @"blockLaunchTimeUpload", @"name": @"拦截启动时间上报", @"note": @"拦截 device_info.db 历史启动记录上报"},
                    @{@"key": @"blockStatCashTelemetry", @"name": @"阻止金额 / 提现统计上报", @"off": @YES, @"note": @"原生 + WebView 实时生效，关掉立刻停"},
                ],
            },
            @{
                @"id": @"forbidden", @"num": @"六", @"name": @"禁区",
                @"subtitle": @"高风险项 · 默认彻底关闭，总一键不碰", @"risk": @YES,
                @"items": @[
                    @{@"key": @"bypassJailbreakDetect", @"name": @"防越狱检测", @"off": @YES, @"note": @"默认关 · 强侵入文件/dyld/Bundle 钩子"},
                    @{@"key": @"spoofKeychain", @"name": @"Keychain 拦截", @"off": @YES, @"note": @"默认关 · 易导致登录态异常"},
                    @{@"key": @"spoofAppGroup", @"name": @"App Group 隔离", @"off": @YES, @"note": @"默认关 · 易影响组件共享数据"},
                    @{@"key": @"spoofWebKitCookie", @"name": @"WebKit Cookie 过滤", @"off": @YES, @"note": @"默认关 · 易导致网页掉登录"},
                    @{@"key": @"spoofUserAgent", @"name": @"自定义 User-Agent", @"off": @YES, @"note": @"默认关 · 易与百度内置 UA 冲突"},
                ],
            },
        ];
    });
    return tiers;
}

#pragma mark - 二、底层开关集合、CUID 子项、持久化与恢复安全策略

static NSArray<NSArray<NSDictionary *> *> *BDSSettingGroups(void) {
    return @[
        @[@{@"key":@"enabled",@"name":@"基础功能"},
          @{@"key":@"spoofAdvertisingIdentifiers",@"name":@"广告标识参数"},
          @{@"key":@"spoofProcessHardware",@"name":@"主机名与内存参数"},
          @{@"key":@"spoofLocale",@"name":@"语言与地区参数"},
          @{@"key":@"spoofCarrier",@"name":@"运营商参数"},
          @{@"key":@"spoofStorage",@"name":@"存储参数"},
          @{@"key":@"cuidIsolation",@"name":@"设备标识(CUID)隔离",@"off":@YES,@"note":@"默认关；X 面板「设备标识(CUID)」手动开，可勾选子项。"}],
        @[@{@"key":@"spoofBaiduSDK",@"name":@"百度身份参数"},
          @{@"key":@"spoofSysctl",@"name":@"系统硬件参数"},
          @{@"key":@"bypassJailbreakDetect",@"name":@"防越狱检测",@"off":@YES},
          @{@"key":@"spoofKeychain",@"name":@"Keychain 拦截",@"off":@YES},
          @{@"key":@"spoofAppGroup",@"name":@"App Group 隔离",@"off":@YES},
          @{@"key":@"spoofWebKitCookie",@"name":@"WebKit Cookie 过滤",@"off":@YES},
          @{@"key":@"spoofUserAgent",@"name":@"自定义 User-Agent",@"off":@YES}],
        @[@{@"key":@"spoofWiFi",@"name":@"Wi-Fi 参数"},
          @{@"key":@"spoofLocalIP",@"name":@"本地 IP 参数"},
          @{@"key":@"spoofPasteboard",@"name":@"剪贴板保护"},
          @{@"key":@"spoofBootTime",@"name":@"启动时间参数"},
          @{@"key":@"spoofCPU",@"name":@"CPU 参数"},
          @{@"key":@"spoofLocation",@"name":@"定位保护"},
          @{@"key":@"spoofProxyDetection",@"name":@"代理检测隐藏",@"note":@"默认开启。随机不关闭。"},
          @{@"key":@"spoofStatfs",@"name":@"剩余空间参数"},
          @{@"key":@"spoofDlopen",@"name":@"dlopen 反检测"},
          @{@"key":@"spoofUbiquity",@"name":@"iCloud 隔离"},
          @{@"key":@"spoofPrivacyPermissions",@"name":@"通讯录与日历保护"},
          @{@"key":@"spoofBattery",@"name":@"电池参数"},
          @{@"key":@"spoofMotionSensors",@"name":@"传感器拟人微晃"},
          @{@"key":@"spoofAudioBrightness",@"name":@"音量与屏幕亮度伪装"},
          @{@"key":@"blockLaunchTimeUpload",@"name":@"拦截启动时间上报"},
          @{@"key":@"blockStatCashTelemetry",@"name":@"阻止金额统计上报",@"off":@YES,@"note":@"注入后开启。关掉立刻停。"}]
    ];
}
static NSArray<NSString *> *BDSRegularKeys(void) {
    NSMutableArray *keys=[NSMutableArray array];
    for (NSArray *group in BDSSettingGroups()) for(NSDictionary *item in group)
        if(![item[@"off"] boolValue]) [keys addObject:item[@"key"]];
    return keys;
}
static NSArray<NSString *> *BDSRiskKeys(void) {
    return @[@"spoofKeychain",@"spoofAppGroup",@"spoofWebKitCookie",@"spoofUserAgent"];
}
// “一键基础”要打开的开关，按组内顺序取前 count 个可改项。
// 关键点：带 @"off":@YES 的项要跳过，不能占名额。
// 否则一旦某个默认关闭的项排在第 count 位之前，它就会被一键基础打开，
// 与“默认关闭”的策略直接打架（防越狱检测、阻止金额统计上报都踩过这个坑）。
// 跳过之后，前面被跳过的名额由后面第一个可改项补上，
// 所以“一键基础打开前 N 个常规开关”的语义保持不变。
static NSArray<NSString *> *BDSFirstEnabledKeys(NSArray<NSDictionary *> *group, NSUInteger count) {
    NSMutableArray *keys=[NSMutableArray array];
    for(NSDictionary *item in group) {
        if([item[@"off"] boolValue]) continue;
        [keys addObject:item[@"key"]];
        if(keys.count>=count) break;
    }
    return keys;
}
static NSArray<NSString *> *BDSSelectedTargetKeys(void) {
    return @[@"spoofBaiduTargetedSystem",@"spoofBaiduTargetedModel",@"spoofBaiduTargetedScreen",@"spoofBaiduTargetedUA",@"spoofBaiduTargetedPush"];
}
static NSArray<NSString *> *BDSTargetedStoredValueKeys(void) {
    return @[@"targetedDeviceProfileName", @"targetedSystemVersion", @"targetedSystemBuild",
             @"targetedHwMachine", @"targetedHwModel", @"targetedScreenHwMachine",
             @"targetedScreenWidth", @"targetedScreenHeight", @"targetedScreenScale",
             @"targetedNativeScreenWidth", @"targetedNativeScreenHeight",
             @"targetedUASystemVersion", @"targetedUASystemBuild",
             @"targetedPushDeviceProfileName", @"targetedPushHwMachine", @"targetedPushHwModel"];
}
// ---- CUID 设备标识隔离：总开关 + 5 个子项（v10.27.04）----
// 总开关 cuidIsolation（见 groups[0]）。下面 5 个子开关各自决定该标识是否容器隔离：
// 子开关默认关。总开关开着时，只有手动打开的子项才按容器隔离。
// 注意：主 CUID 与 IID 物理上共用同一套钥匙串、SDK 一起生成，无法只换一个，
// 建议这两个一起开/关；统计 CUID / PPA CUID / UTDID 可完全独立选择。
static NSArray<NSString *> *BDSCuidSlotKeys(void) {
    return @[@"cuid", @"iid", @"mtjNewCuid", @"ppaCuid", @"utdid"];
}
static NSString *BDSCuidChildKeyForSlot(NSString *slot) {
    return [NSString stringWithFormat:@"cuidChild_%@", slot];
}
// UI 读取某子项：没写过时默认关。手动打开后保持开。
static BOOL BDSCuidChildEnabled(NSDictionary *config, NSString *slot) {
    if (![config isKindOfClass:NSDictionary.class] || !slot.length) return NO;
    id v = config[BDSCuidChildKeyForSlot(slot)];
    return v ? [v boolValue] : NO;
}
static NSUInteger BDSCuidEnabledChildCount(NSDictionary *config) {
    NSUInteger count = 0;
    for (NSString *slot in BDSCuidSlotKeys()) {
        if (BDSCuidChildEnabled(config, slot)) count++;
    }
    return count;
}
static NSUInteger BDSTierEnabledCount(NSDictionary *config, NSDictionary *tier) {
    if (![config isKindOfClass:NSDictionary.class] || ![tier isKindOfClass:NSDictionary.class]) return 0;
    NSUInteger count = 0;
    for (NSDictionary *item in tier[@"items"]) {
        NSString *key = item[@"key"];
        if (!key.length) continue;
        id stored = config[key];
        BOOL on = stored ? [stored boolValue]
                         : ([key isEqualToString:@"blockLaunchTimeUpload"] ||
                            [key isEqualToString:@"spoofProxyDetection"]);
        if (on) count++;
    }
    return count;
}
static NSString *BDSTierBadgeText(NSDictionary *config, NSDictionary *tier) {
    if (![config isKindOfClass:NSDictionary.class]) return @"先选容器";
    NSArray *items = tier[@"items"];
    NSUInteger on = BDSTierEnabledCount(config, tier);
    NSUInteger total = items.count;
    if ([tier[@"risk"] boolValue]) {
        return on == 0 ? [NSString stringWithFormat:@"0/%lu 全关", (unsigned long)total]
                       : [NSString stringWithFormat:@"⚠ %lu/%lu 已开", (unsigned long)on, (unsigned long)total];
    }
    if ([tier[@"id"] isEqualToString:@"god"] && [config[@"cuidIsolation"] boolValue]) {
        return [NSString stringWithFormat:@"%lu/%lu · %lu子项",
                (unsigned long)on, (unsigned long)total, (unsigned long)BDSCuidEnabledChildCount(config)];
    }
    return [NSString stringWithFormat:@"%lu/%lu 开", (unsigned long)on, (unsigned long)total];
}
static NSString *BDSTierSummaryLine(NSDictionary *config) {
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    for (NSDictionary *tier in BDSTierDefinitions()) {
        NSUInteger on = BDSTierEnabledCount(config, tier);
        NSString *name = tier[@"name"];
        if ([tier[@"risk"] boolValue]) {
            [parts addObject:on == 0 ? [NSString stringWithFormat:@"%@全关", name]
                                     : [NSString stringWithFormat:@"%@⚠%lu", name, (unsigned long)on]];
        } else {
            [parts addObject:on > 0 ? [NSString stringWithFormat:@"%@✓", name]
                                    : [NSString stringWithFormat:@"%@关", name]];
        }
    }
    return [parts componentsJoinedByString:@"  "];
}
static BOOL BDSRandomModeWasRun(NSDictionary *config, NSString *mode) {
    if (![config isKindOfClass:NSDictionary.class] || !mode.length) return NO;
    NSString *flag = [NSString stringWithFormat:@"didRandomize%@%@",
                      [[mode substringToIndex:1] uppercaseString], [mode substringFromIndex:1]];
    id stored = config[flag];
    if (stored) return [stored boolValue];
    if ([mode isEqualToString:@"targeted"] && [config[@"targetedGeneratedAt"] doubleValue] > 0) return YES;
    return [config[@"managerRandomMode"] isEqualToString:mode] &&
           [config[@"managerGeneratedAt"] doubleValue] > 0;
}
static void BDSMarkRandomModeRun(NSMutableDictionary *config, NSString *mode) {
    if (!config || !mode.length) return;
    NSString *flag = [NSString stringWithFormat:@"didRandomize%@%@",
                      [[mode substringToIndex:1] uppercaseString], [mode substringFromIndex:1]];
    config[flag] = @YES;
}
static NSMutableDictionary *BDSConfigForPersistentStorage(NSDictionary *config) {
    NSMutableDictionary *stored = [config mutableCopy] ?: [NSMutableDictionary dictionary];
    BOOL selected = [stored[@"spoofBaiduTargeted"] boolValue];
    if (!selected) {
        for (NSString *key in BDSSelectedTargetKeys()) {
            if ([stored[key] boolValue]) { selected = YES; break; }
        }
    }
    if (!selected && !BDSRandomModeWasRun(stored, @"targeted")) {
        for (NSString *key in BDSTargetedStoredValueKeys()) [stored removeObjectForKey:key];
        [stored removeObjectForKey:@"targetedGeneratedAt"];
    }
    [stored removeObjectForKey:@"managerResolvedPath"];
    return stored;
}
static NSDictionary *BDSSafeSwitchValues(void) {
    NSMutableDictionary *values=[NSMutableDictionary dictionary];
    for(NSString *key in BDSRegularKeys()) values[key]=@NO;
    for(NSString *key in BDSRiskKeys()) values[key]=@NO;
    values[@"bypassJailbreakDetect"]=@NO;
    for(NSString *key in BDSSelectedTargetKeys()) values[key]=@NO;
    values[@"spoofScreen"]=@NO;
    values[@"spoofBaiduTargeted"]=@NO;
    // CUID 设备标识隔离是默认关闭、仅一键基础打开的项（不在 RegularKeys 里），
    // 恢复安全时也要显式关掉，否则 merge 保存会保留它上一次被一键基础打开的状态。
    values[@"cuidIsolation"]=@NO;
    // CUID 5 个子开关恢复安全时一并关掉。默认也是关。
    for (NSString *slot in BDSCuidSlotKeys()) values[BDSCuidChildKeyForSlot(slot)]=@NO;
    // 恢复安全会关掉其它开关。代理检测隐藏保持开，不跟随机、也不跟这一键走。
    values[@"spoofProxyDetection"]=@YES;
    values[@"proxyHideDefaultOn"]=@YES;
    return values;
}
// 老配置在 1.8.1 被写成关，只有一键基础才会再打开。这里补开一次。
// 之后在开关里手动关掉仍然有效。
static void BDSKeepProxyHideOn(NSMutableDictionary *config, NSDictionary *saved) {
    if ([saved[@"proxyHideDefaultOn"] boolValue]) return;
    config[@"spoofProxyDetection"] = @YES;
    config[@"proxyHideDefaultOn"] = @YES;
}
static void BDSSeedInitialIdentities(NSMutableDictionary *config, NSDictionary *saved) {
    for(NSString *key in @[@"idfa",@"idfv",@"deviceID",@"cuid",@"utdid"]) {
        id value=saved[key];
        if([value isKindOfClass:NSString.class] && [value length]) { config[key]=value; continue; }
        NSString *fresh=NSUUID.UUID.UUIDString;
        if([key isEqualToString:@"cuid"] || [key isEqualToString:@"utdid"]) fresh=[fresh stringByReplacingOccurrencesOfString:@"-" withString:@""];
        config[key]=[key isEqualToString:@"utdid"]?fresh.lowercaseString:fresh.uppercaseString;
    }
}
// Initialization is separate from randomization. Explicit saved choices survive.
static void BDSApplyInitialDefaults(NSMutableDictionary *config, NSDictionary *saved) {
    for(NSString *key in BDSRegularKeys()) config[key]=saved[key] ?: @YES;
    for(NSString *key in BDSRiskKeys()) config[key]=saved[key] ?: @NO;
    for(NSString *key in BDSSelectedTargetKeys()) config[key]=saved[key] ?: @NO;
    config[@"spoofBaiduTargeted"]=saved[@"spoofBaiduTargeted"] ?: @NO;
    config[@"spoofScreen"]=@NO;
    config[@"targetedScreenHwMachine"]=saved[@"targetedScreenHwMachine"] ?: config[@"targetedHwMachine"] ?: @"iPhone14,6";
    // 必须写至少当前最低迁移版本号，但绝不能把已经抬高到 190/192 的版本再按回 189，
    // 否则 ver < 190 之类的迁移会在后续启动重复触发并改写已保存开关。
    if ([config[@"configVersion"] integerValue] < 189) {
        config[@"configVersion"]=@189;
    }
}

#pragma mark - 三、随机生成器（Wi-Fi / 磁盘比例 / 设备名）

// ---- 随机 WiFi SSID（一键基础时自动配一个）----
//
// 为什么需要：插件的 CNCopyCurrentNetworkInfo 钩子只有在 wifiSSID 非空时才返回伪造值，
// 留空则返回 NULL。虽然 NULL 也不算泄露，但“有 Wi-Fi 权限却读不到任何网络”本身不自然。
// 所以一键基础顺手配一个常见的、烂大街的名字，让返回结果看起来像普通用户。
//
// 取名原则：
//   1. 只用真实世界最常见的形态（运营商光猫 / 路由器出厂名 / 大众化个人名）
//   2. 不用随机乱码 —— 生僻名比 NULL 更显眼
//   3. 交给组合生成而不是硬编字符串：多设备场景下（几十台）撞名会变成关联信号，
//      硬编几十个名字必然重复，组合生成可把空间扩到万级
//
// 长度：全部 ASCII 且 <= 20 字节，远小于 g_wifiSSID 的 64 字节缓冲。
static NSString *BDSRandomHexLower(NSUInteger digits) {
    static const char *set = "0123456789abcdef";
    char buf[8];
    if (digits == 0 || digits >= sizeof(buf)) digits = 4;
    for (NSUInteger i = 0; i < digits; i++) buf[i] = set[arc4random_uniform(16)];
    buf[digits] = '\0';
    return [NSString stringWithUTF8String:buf];
}
static NSString *BDSRandomSensorSeedHex(void) {
    uint64_t v = 0;
    arc4random_buf(&v, sizeof(v));
    if (v == 0) v = 0x5A3C9E1B2D4F8A61ULL;
    return [NSString stringWithFormat:@"%016llX", (unsigned long long)v];
}
static NSArray<NSString *> *BDSCommonSSIDPool(void) {
    return @[@"ChinaNet-7Fk2", @"CMCC-5G-Home", @"TP-LINK_5F2A", @"MERCURY_2F88",
             @"Tenda_4A6C20", @"HUAWEI-3F8A", @"Xiaomi_5G", @"NETGEAR-Home",
             @"HOME-2.4G", @"HOME-5G", @"HomeWiFi", @"FamilyWiFi",
             @"WIFI-201", @"WiFi-A1B2", @"MyHome-5G", @"ChinaUnicom-Home"];
}
static NSString *BDSRandomCommonSSID(void) {
    // 四类形态按真实占比加权：运营商光猫最多，其次是路由器出厂名，个人命名其次
    NSUInteger kind = arc4random_uniform(100);
    if (kind < 34) {
        // 运营商光猫：ChinaNet-xxxx / CMCC-xxxx / ChinaUnicom-xxxx / ChinaTelecom-xxxx
        NSArray *isp = @[@"ChinaNet-", @"CMCC-", @"ChinaUnicom-", @"ChinaTelecom-", @"CU-"];
        NSString *p = isp[arc4random_uniform((uint32_t)isp.count)];
        // 光猫后缀有 4 位十六进制，也有 4 位纯数字
        NSString *suffix = arc4random_uniform(2)
            ? BDSRandomHexLower(4)
            : [NSString stringWithFormat:@"%04u", arc4random_uniform(10000)];
        return [p stringByAppendingString:suffix];
    }
    if (kind < 62) {
        // 路由器出厂默认名：TP-LINK_XXXX / MERCURY_XXXX / Tenda_xxxxxx / HUAWEI-XXXX / Xiaomi_XXXX
        NSUInteger r = arc4random_uniform(5);
        if (r == 0) return [@"TP-LINK_" stringByAppendingString:[BDSRandomHexLower(4) uppercaseString]];
        if (r == 1) return [@"MERCURY_" stringByAppendingString:[BDSRandomHexLower(4) uppercaseString]];
        if (r == 2) return [@"Tenda_" stringByAppendingString:BDSRandomHexLower(6)];
        if (r == 3) return [@"HUAWEI-" stringByAppendingString:BDSRandomHexLower(4)];
        return [@"Xiaomi_" stringByAppendingString:[BDSRandomHexLower(4) uppercaseString]];
    }
    if (kind < 82) {
        // 大众化个人命名 + 常见区分后缀
        NSArray *base = @[@"HOME", @"Home", @"MyHome", @"Family", @"WiFi", @"WIFI",
                          @"HomeWiFi", @"MyWiFi", @"House", @"Sweet Home"];
        NSArray *tail = @[@"-2.4G", @"-5G", @"_5G", @"-WiFi", @"_2.4G", @""];
        NSString *b = base[arc4random_uniform((uint32_t)base.count)];
        NSString *s = tail[arc4random_uniform((uint32_t)tail.count)];
        NSString *name = [b stringByAppendingString:s];
        // 一半概率再加个门牌/年份后缀，进一步降低撞名
        if (arc4random_uniform(2)) {
            NSArray *num = @[[NSString stringWithFormat:@"%u", 101 + arc4random_uniform(1900)],
                             [NSString stringWithFormat:@"%u", 2018 + arc4random_uniform(9)]];
            name = [name stringByAppendingFormat:@"-%@", num[arc4random_uniform(2)]];
        }
        return name;
    }
    // 少量固定形态，取自真实常见名（保留原池，分布上更自然）
    NSArray *fixed = BDSCommonSSIDPool();
    return fixed[arc4random_uniform((uint32_t)fixed.count)];
}
// 家用路由器地址。前三字节用常见厂商号，后三字节随机。跟 SSID 一起写入配置，重开不换。
// 名字和路由器厂商要成套：水星用 TP-Link 的号，光猫用华为的号。
static int BDSWiFiBrandForSSID(NSString *ssid) {
    if ([ssid hasPrefix:@"TP-LINK"] || [ssid hasPrefix:@"MERCURY"]) return 1;
    if ([ssid hasPrefix:@"HUAWEI"] || [ssid hasPrefix:@"ChinaNet"] || [ssid hasPrefix:@"CMCC"] ||
        [ssid hasPrefix:@"ChinaUnicom"] || [ssid hasPrefix:@"ChinaTelecom"] || [ssid hasPrefix:@"CU-"]) return 2;
    if ([ssid hasPrefix:@"Xiaomi"]) return 3;
    if ([ssid hasPrefix:@"Tenda"]) return 4;
    return 0;
}
static const char *BDSWiFiOUIForBrand(int brand) {
    static const char *tplink[] = {"50:c7:bf", "14:cc:20", "b0:95:8e"};
    static const char *huawei[] = {"00:e0:fc", "04:f9:38", "48:ad:08"};
    static const char *xiaomi[] = {"28:6c:07", "64:09:80", "50:64:2b"};
    static const char *tenda[] = {"c8:3a:35"};
    static const char *home[] = {"50:c7:bf", "14:cc:20", "00:e0:fc", "28:6c:07", "c8:3a:35"};
    const char **list = home;
    uint32_t count = 5;
    if (brand == 1) { list = tplink; count = 3; }
    else if (brand == 2) { list = huawei; count = 3; }
    else if (brand == 3) { list = xiaomi; count = 3; }
    else if (brand == 4) { list = tenda; count = 1; }
    return list[arc4random_uniform(count)];
}
static NSString *BDSRandomBSSIDWithOUI(const char *oui) {
    return [NSString stringWithFormat:@"%s:%02x:%02x:%02x",
            oui, arc4random_uniform(256), arc4random_uniform(256), arc4random_uniform(256)];
}
static NSString *BDSRandomBSSIDForSSID(NSString *ssid) {
    return BDSRandomBSSIDWithOUI(BDSWiFiOUIForBrand(BDSWiFiBrandForSSID(ssid)));
}
static NSDictionary *BDSRandomWiFiPair(void) {
    NSString *ssid = BDSRandomCommonSSID();
    return @{@"ssid": ssid, @"bssid": BDSRandomBSSIDForSSID(ssid)};
}
// 剩余空间按容量的 18%–76% 抽，避开刚好一半。同一个容器抽一次就固定。
static NSUInteger BDSRandomDiskFreePercent(void) {
    NSUInteger pct = 18 + arc4random_uniform(59);
    if (pct == 50) pct = 37;
    return pct;
}
static BOOL BDSBSSIDLooksReal(NSString *bssid) {
    if (bssid.length != 17) return NO;
    if ([bssid isEqualToString:@"00:00:00:00:00:00"]) return NO;
    for (NSUInteger i = 0; i < 17; i++) {
        unichar c = [bssid characterAtIndex:i];
        if (i % 3 == 2) {
            if (c != ':') return NO;
        } else if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'))) {
            return NO;
        }
    }
    return YES;
}


// ---- 随机设备名（一键基础时自动配一个）----
//
// 为什么需要：原来是 "iPhone-" + 6 位十六进制（如 iPhone-CB1E42）。
// 这个格式真人不会用 —— 连字符加随机码是明显的程序生成特征；
// 而且多台设备全用同一模板，“整齐”本身就是关联信号。
//
// 三个出口都会读它：UIDevice.name / NSProcessInfo.hostName / kern.hostname，
// 所以必须像真人命名。按中文 iOS 用户的真实习惯分五类加权：
//   名字 + 的iPhone（最多）/ 名字 + 的iPhone 型号 / 家庭称呼 / 网名外号 / 英文名 / 纯型号
// 组合空间 55,000+ 种（150 姓 × 320 名 = 48,000 主力池占 68%，大幅压低家庭称呼与纯机型至各 3%），
// 50–300 台设备同时跑也极难撞重名，且长度全部远小于 32 字符上限。
static NSString *BDSRandomDeviceNameForModel(NSString *marketingName) {
    static NSArray<NSString *> *surnames;
    static NSArray<NSString *> *givens;
    static NSArray<NSString *> *singleGivens;
    static NSArray<NSString *> *nicknames;
    static NSArray<NSString *> *family;
    static NSArray<NSString *> *english;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        surnames = @[
            @"王", @"李", @"张", @"刘", @"陈", @"杨", @"黄", @"赵", @"吴", @"周",
            @"徐", @"孙", @"马", @"朱", @"胡", @"郭", @"何", @"林", @"高", @"罗",
            @"郑", @"梁", @"谢", @"宋", @"唐", @"许", @"韩", @"冯", @"邓", @"曹",
            @"彭", @"曾", @"肖", @"田", @"董", @"袁", @"潘", @"蒋", @"蔡", @"余",
            @"杜", @"叶", @"程", @"苏", @"魏", @"吕", @"丁", @"任", @"沈", @"姚",
            @"卢", @"姜", @"崔", @"钟", @"谭", @"陆", @"汪", @"范", @"金", @"石",
            @"廖", @"贾", @"夏", @"韦", @"方", @"白", @"邹", @"孟", @"熊", @"秦",
            @"邱", @"江", @"尹", @"薛", @"段", @"雷", @"侯", @"龙", @"史", @"陶",
            @"黎", @"贺", @"顾", @"毛", @"郝", @"龚", @"邵", @"万", @"钱", @"严",
            @"覃", @"武", @"戴", @"莫", @"孔", @"向", @"汤", @"常", @"康", @"易",
            @"乔", @"赖", @"文", @"施", @"洪", @"牛", @"樊", @"兰", @"温", @"季",
            @"俞", @"章", @"鲁", @"葛", @"伍", @"申", @"尤", @"毕", @"聂", @"丛",
            @"焦", @"柳", @"邢", @"路", @"岳", @"齐", @"沿", @"梅", @"辛", @"庄",
            @"管", @"祝", @"左", @"涂", @"谷", @"祁", @"时", @"舒", @"耿", @"牟",
            @"卜", @"路", @"詹", @"关", @"苗", @"凌", @"费", @"纪", @"靳", @"童"
        ];
        singleGivens = @[
            @"伟", @"芳", @"娜", @"敏", @"静", @"丽", @"强", @"磊", @"军", @"洋",
            @"勇", @"艳", @"杰", @"娟", @"涛", @"明", @"超", @"霞", @"平", @"刚",
            @"英", @"华", @"玉", @"兰", @"春", @"梅", @"文", @"辉", @"力", @"建",
            @"波", @"斌", @"宇", @"浩", @"鑫", @"帆", @"琳", @"佳", @"婷", @"雪",
            @"鹏", @"亮", @"飞", @"龙", @"凯", @"峰", @"阳", @"晨", @"曦", @"涵",
            @"怡", @"欣", @"悦", @"昊", @"睿", @"哲", @"楠", @"倩", @"颖", @"洁",
            @"博", @"轩", @"瑞", @"豪", @"泽", @"铭", @"辰", @"航", @"诚", @"嘉",
            @"宁", @"安", @"然", @"琪", @"瑶", @"薇", @"菲", @"萍", @"红", @"燕",
            @"莉", @"琴", @"玲", @"丹", @"晴", @"雨", @"露", @"萌", @"甜", @"乐",
            @"欢", @"畅", @"达", @"成", @"东", @"南", @"西", @"北", @"中", @"立",
            @"新", @"伟", @"俊", @"帅", @"威", @"健", @"松", @"柏", @"林", @"森",
            @"海", @"河", @"江", @"川", @"山", @"岳", @"岩", @"川", @"星", @"月",
            @"云", @"风", @"雷", @"电", @"霜", @"秋", @"冬", @"夏", @"青", @"蓝",
            @"彤", @"芸", @"茜", @"萱", @"雯", @"晶", @"莹", @"珊", @"珍", @"珠",
            @"慧", @"巧", @"美", @"佳", @"妮", @"娇", @"婉", @"柔", @"雅", @"清",
            @"扬", @"驰", @"远", @"志", @"宏", @"伟", @"盛", @"兴", @"旺", @"发"
        ];
        givens = @[
            @"伟", @"芳", @"娜", @"敏", @"静", @"丽", @"强", @"磊", @"军", @"洋",
            @"勇", @"艳", @"杰", @"娟", @"涛", @"明", @"超", @"霞", @"平", @"刚",
            @"英", @"华", @"玉", @"兰", @"春", @"梅", @"文", @"辉", @"力", @"建",
            @"波", @"斌", @"宇", @"浩", @"鑫", @"帆", @"琳", @"佳", @"婷", @"雪",
            @"鹏", @"亮", @"飞", @"龙", @"凯", @"峰", @"阳", @"晨", @"曦", @"涵",
            @"怡", @"欣", @"悦", @"昊", @"睿", @"哲", @"楠", @"倩", @"颖", @"洁",
            @"博", @"轩", @"瑞", @"豪", @"泽", @"铭", @"辰", @"航", @"诚", @"嘉",
            @"宁", @"安", @"然", @"琪", @"瑶", @"薇", @"菲", @"萍", @"红", @"燕",
            @"子涵", @"雨欣", @"梓萱", @"一诺", @"浩然", @"子轩", @"沐辰", @"思远",
            @"若曦", @"语嫣", @"俊杰", @"家豪", @"雅静", @"梦琪", @"婉婷", @"志强",
            @"建军", @"建华", @"秀英", @"桂英", @"玉梅", @"淑珍", @"秀兰", @"国强",
            @"晓明", @"晓东", @"小燕", @"小红", @"丹丹", @"莉莉", @"媛媛", @"涛涛",
            @"宇航", @"博文", @"明轩", @"天宇", @"泽洋", @"梓豪", @"晨曦", @"嘉豪",
            @"思琪", @"欣怡", @"诗涵", @"可馨", @"语桐", @"艺涵", @"佳怡", @"依诺",
            @"书瑶", @"若雪", @"静怡", @"婉清", @"诗雨", @"语汐", @"安琪", @"乐萱",
            @"皓轩", @"瑞霖", @"致远", @"俊驰", @"雨泽", @"烨磊", @"晟睿", @"文昊",
            @"修洁", @"黎昕", @"远航", @"旭尧", @"圣杰", @"俊楠", @"鸿涛", @"伟祺",
            @"荣轩", @"越泽", @"浩宇", @"瑾瑜", @"皓月", @"擎苍", @"明杰", @"立诚",
            @"立轩", @"立辉", @"峻熙", @"嘉懿", @"煜城", @"懿轩", @"烨伟", @"苑博",
            @"伟泽", @"熠彤", @"鸿煊", @"博涛", @"烨霖", @"烨华", @"煜祺", @"智宸",
            @"正豪", @"昊然", @"明杰", @"立诚", @"弘文", @"哲瀚", @"鑫鹏", @"致远",
            @"俊驰", @"雨泽", @"健柏", @"鹏涛", @"炎彬", @"鹤轩", @"越彬", @"风华",
            @"靖琪", @"明辉", @"伟诚", @"明轩", @"绍辉", @"健柏", @"英杰", @"修杰",
            @"志泽", @"弘文", @"峻熙", @"嘉懿", @"泽楷", @"宇泽", @"子墨", @"锦程",
            @"景行", @"书航", @"清扬", @"逸飞", @"彦祖", @"承宇", @"启明", @"德华",
            @"国庆", @"建国", @"海涛", @"文博", @"金龙", @"永强", @"志勇", @"亚军",
            @"春梅", @"秋菊", @"冬梅", @"海燕", @"彩霞", @"艳丽", @"翠花", @"桂兰",
            @"玉兰", @"淑芬", @"丽娟", @"丽华", @"丽娜", @"美玲", @"亚男", @"凤英",
            @"晓红", @"晓芳", @"晓丽", @"晓敏", @"晓静", @"晓燕", @"晓霞", @"晓梅",
            @"晓华", @"晓玲", @"晓萍", @"晓丹", @"晓琳", @"晓婷", @"晓雪", @"晓蕾",
            @"佳琪", @"佳妮", @"佳慧", @"佳敏", @"佳佳", @"冰冰", @"婷婷", @"甜甜",
            @"琳琳", @"雯雯", @"静静", @"菲菲", @"萌萌", @"欣欣", @"乐乐", @"欢欢",
            @"明霞", @"玉珍", @"月华", @"素芳", @"素珍", @"慧敏", @"慧芳", @"慧娟",
            @"雪梅", @"雪莲", @"雪琴", @"雪燕", @"春燕", @"春红", @"春芳", @"春华",
            @"海峰", @"海波", @"海明", @"海亮", @"海龙", @"海平", @"海东", @"海超",
            @"文杰", @"文涛", @"文斌", @"文辉", @"文强", @"文军", @"文明", @"文华",
            @"志明", @"志刚", @"志伟", @"志鹏", @"志超", @"志远", @"志斌", @"志军",
            @"永刚", @"永明", @"永华", @"永生", @"永军", @"永平", @"永峰", @"永利",
            @"正宇", @"正阳", @"正东", @"正华", @"振华", @"振东", @"振宇", @"振强",
            @"凯旋", @"凯文", @"凯乐", @"瑞雪", @"瑞琪", @"瑞阳", @"瑞峰", @"瑞涛"
        ];
        nicknames = @[
            @"团子", @"土豆", @"大熊", @"喵喵", @"果果", @"大宝", @"小可爱", @"蜜桃",
            @"布丁", @"崽崽", @"阿杰", @"小胖", @"奶茶", @"豆豆", @"球球", @"小七",
            @"元宝", @"汤圆", @"橘子汽水", @"半糖去冰", @"风轻云淡", @"浅笑安然", @"青衫落拓", @"南风知意",
            @"北巷清风", @"星河滚烫", @"落日余晖", @"人间理想", @"浮生若梦", @"岁月静好", @"向阳而生", @"静待花开",
            @"夏目友人", @"草莓牛奶", @"芒果布丁", @"芝士奶盖", @"焦糖玛奇朵", @"冰美式", @"椰子冻", @"抹茶拿铁",
            @"烤冷面", @"小笼包", @"红烧肉", @"火锅英雄", @"麻辣烫", @"螺蛳粉", @"煎饼果子", @"肉夹馍",
            @"糯米糍", @"泡芙小姐", @"可乐加冰", @"雪碧透心凉", @"柠檬茶", @"蜜雪冰城", @"杨枝甘露", @"芋泥波波",
            @"小丸子", @"蜡笔小新", @"皮卡丘", @"多啦A梦", @"可达鸭", @"卡比兽", @"杰尼龟", @"小火龙",
            @"柯南迷", @"路飞", @"索隆", @"鸣人", @"卡卡西", @"大橘为重", @"柴犬日记", @"柯基小短腿",
            @"哈士奇", @"布偶猫", @"折耳猫", @"美短猫", @"加菲猫", @"小刺猬", @"垂耳兔", @"仓鼠球",
            @"追风少年", @"斜阳晚照", @"清风徐来", @"明月清风", @"白茶清欢", @"烟雨江南", @"一叶知秋", @"春暖花开",
            @"听雨轩", @"望月楼", @"竹林听风", @"寒江独钓", @"仗剑天涯", @"笑傲江湖", @"独孤求败", @"风云再起",
            @"沧海一声笑", @"浪迹天涯", @"踏雪寻梅", @"煮酒论英雄", @"策马奔腾", @"纵横四海", @"披荆斩棘", @"乘风破浪",
            @"星辰大海", @"逐梦人", @"逆光飞翔", @"不负韶华", @"初心不改", @"砥砺前行", @"未来可期", @"平安喜乐",
            @"万事胜意", @"顺遂无虞", @"吉祥如意", @"福星高照", @"招财进宝", @"恭喜发财", @"一夜暴富", @"躺平青年",
            @"咸鱼翻身", @"早睡早起", @"熬夜冠军", @"干饭人", @"摸鱼达人", @"打工人", @"快乐星球", @"人间清醒",
            @"温柔本身", @"甜度满分", @"元气满满", @"活力四射", @"阳光男孩", @"邻家女孩", @"文艺青年", @"佛系少年",
            @"自由如风", @"随遇而安", @"顺其自然", @"宁静致远", @"淡泊明志", @"知足常乐", @"心如止水", @"波澜不惊",
            @"花开花落", @"云卷云舒", @"潮起潮落", @"日出日落", @"朝朝暮暮", @"岁岁年年", @"长乐未央", @"一纸荒年",
            @"半世流离", @"浅夏微凉", @"初秋微风", @"暖冬斜阳", @"盛夏光年", @"彼岸花开", @"樱花树下", @"梧桐细雨",
            @"青梅煮酒", @"红袖添香", @"墨染流年", @"锦瑟年华", @"流光易逝", @"韶华易老", @"旧时光", @"慢生活",
            @"小确幸", @"大梦想", @"微光成炬", @"萤火之森", @"天空之城", @"千与千寻", @"龙猫巴士", @"哈尔城堡",
            @"海风轻吹", @"山野清风", @"林间小鹿", @"溪边白鹭", @"晚风轻拂", @"星光点点", @"月色温柔", @"晨光微熹"
        ];
        family = @[
            @"老爸", @"老妈", @"老婆", @"老公", @"闺女", @"儿子",
            @"弟弟", @"妹妹", @"爷爷", @"奶奶", @"姥姥", @"姥爷",
            @"姐姐", @"哥哥", @"媳妇", @"大伯", @"姑姑", @"舅舅"
        ];
        english = @[
            @"David", @"Amy", @"Kevin", @"Lily", @"Tom", @"Jack", @"Lucy", @"Sunny",
            @"Jason", @"Cindy", @"Peter", @"Alice", @"Alex", @"Anna", @"Ben", @"Bella",
            @"Chris", @"Chloe", @"Daniel", @"Diana", @"Eric", @"Emma", @"Frank", @"Fiona",
            @"George", @"Grace", @"Henry", @"Hannah", @"Ivan", @"Iris", @"James", @"Jenny",
            @"Leo", @"Luna", @"Mark", @"Mia", @"Nick", @"Nina", @"Oscar", @"Olivia",
            @"Paul", @"Penny", @"Ryan", @"Rose", @"Sam", @"Sara", @"Tony", @"Tina",
            @"Victor", @"Vicky", @"Will", @"Wendy", @"Yuki", @"Zoe", @"Aaron", @"Amber",
            @"Brian", @"Candy", @"Carl", @"Cathy", @"Derek", @"Doris", @"Dylan", @"Elena",
            @"Ethan", @"Eva", @"Felix", @"Gina", @"Harry", @"Helen", @"Ian", @"Ivy",
            @"Jay", @"Jessie", @"Joey", @"Joy", @"Justin", @"Karen", @"Kate", @"Kelly",
            @"Ken", @"Kimi", @"Kyle", @"Laura", @"Liam", @"Lina", @"Linda", @"Lisa",
            @"Lucas", @"Maggie", @"Mandy", @"Martin", @"Mary", @"Max", @"May", @"Megan",
            @"Mike", @"Momo", @"Nancy", @"Nathan", @"Nora", @"Owen", @"Patty", @"Rachel",
            @"Ray", @"Ricky", @"Robin", @"Ruby", @"Sean", @"Selina", @"Simon", @"Sophia",
            @"Stella", @"Steve", @"Susan", @"Terry", @"Tim", @"Tracy", @"Vivian", @"William"
        ];
    });
    NSString *model = marketingName.length ? marketingName : @"iPhone";

    NSUInteger kind = arc4random_uniform(100);
    // 0-67   (68%) 完整姓名 + 的iPhone（150×320 = 48,000 种主力池）
    // 68-81  (14%) 口语称呼（老X/小X/阿X）+ 的iPhone / 的机型（~6,000+ 种）
    // 82-88  (7%)  中文日常网名 / 昵称（180+ 词 × 2 格式）
    // 89-93  (5%)  英文名（120 词 × 2 格式）
    // 94-96  (3%)  家庭称呼 + 的iPhone（18 种去重）
    // 97-99  (3%)  纯型号（跟抽中机型一致）
    if (kind < 68) {
        NSString *who = [surnames[arc4random_uniform((uint32_t)surnames.count)]
                         stringByAppendingString:givens[arc4random_uniform((uint32_t)givens.count)]];
        return [who stringByAppendingString:@"的iPhone"];
    }
    if (kind < 82) {
        NSUInteger r = arc4random_uniform(3);
        NSString *who;
        if (r == 0) who = [@"老" stringByAppendingString:surnames[arc4random_uniform((uint32_t)surnames.count)]];
        else if (r == 1) who = [@"小" stringByAppendingString:surnames[arc4random_uniform((uint32_t)surnames.count)]];
        else who = [@"阿" stringByAppendingString:singleGivens[arc4random_uniform((uint32_t)singleGivens.count)]];
        return arc4random_uniform(2) ? [who stringByAppendingFormat:@"的%@", model]
                                     : [who stringByAppendingString:@"的iPhone"];
    }
    if (kind < 89) {
        NSString *n = nicknames[arc4random_uniform((uint32_t)nicknames.count)];
        return arc4random_uniform(2) ? [n stringByAppendingString:@"的iPhone"] : n;
    }
    if (kind < 94) {
        NSString *e = english[arc4random_uniform((uint32_t)english.count)];
        return arc4random_uniform(2) ? [e stringByAppendingString:@"的iPhone"] : e;
    }
    if (kind < 97) {
        NSString *f = family[arc4random_uniform((uint32_t)family.count)];
        return [f stringByAppendingString:@"的iPhone"];
    }
    return model;
}
