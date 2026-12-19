// ============================================================================
//  BDSCraneManager.m —— 卍解（X）Crane 多容器配置管理器
//  --------------------------------------------------------------------------
//  目录：
//    一、机型与系统资料池（与插件 M 保持 29 机型完全一致）
//    二、配置生成（基础 / 高级 / 定向 / 总一键 + 屏幕/系统定向同步）
//    三、Crane 动态库加载与子进程安全探针
//    四、管理器主界面（容器列表 + 总一键 + 六级功能分区）
//    五、配置落盘校验与推送编号清理
//
//  12.20.09：定时启动页左上「返回」放大到与右上「关闭」同尺寸（51×31pt）左右对称；关闭管理器与自动关闭极速均走桌面多任务上滑式彻底清除（多任务列表不留卡片）。
//  12.20.08：定时启动二级页改自动保存、左上「返回」右上大号「关闭」（彻底退出管理器，后台照常运行）；新增运行后随机时长自动关闭极速并锁屏、重抽按钮与一屏5条开/关记录。
//  12.20.07：首页定时行精简为2行且随机时刻红字醒目；收紧首页和二级页留白；二级页去掉说明和解锁诊断行，已启动记录后备注「开了」且本次启动红字显示。
//  12.20.06：修正内置亮屏模块打包路径为 /var/jb/Library/MobileSubstrate/DynamicLibraries/，避免顶掉 ElleKit 软链接。
//  12.20.05：合并亮屏打开模块进管理器安装包，定时启动显示亮屏就绪状态，应用版本移到底部，定时范围改为 8 格直接覆盖输入。
//  12.20.04：版本号跟着插件。定时启动与最近 5 次历史保持不变。
//  12.20.03：版本号跟着插件。定时启动与最近 5 次历史保持不变。
//  12.20.02：定时启动共用状态锁，显示最近 5 次成功记录。
//  12.20.01：编号改到 12 月 20 日。功能和 12.17.31 一样。
//  12.17.31：版本号跟着插件。亮屏检查用的调试已拿掉。
//  12.17.30：版本号跟着插件。屏幕关着时改走模拟锁屏键。
//  12.17.29：版本号跟着插件。自动亮屏来源改成 2。
//  12.17.28：版本号跟着插件。亮屏包记下亮屏来源。
//  12.17.27：版本号跟着插件。亮屏后 0.5 秒关掉屏幕关闭模式。
//  12.17.26：版本号跟着插件。系统版本那一行改成锁屏方法列表。
//  12.17.25：版本号跟着插件。解锁前那一行多写屏幕关闭模式和外观。
//  12.17.24：版本号跟着插件。解开后仍等 2 秒再打开。
//  12.17.23：版本号跟着插件。解开后仍等 2 秒再打开。
//  12.17.22：版本号跟着插件。解开后仍等 2 秒再打开。
//  12.17.21：版本号跟着插件。解开后仍等 2 秒再打开。
//  12.17.20：版本号跟着插件。解开后仍等 2 秒再打开。
//  12.17.19：版本号跟着插件。解开后仍等 2 秒再打开。
//  12.17.18：主界面单独一项「填写应用版本」。解开后仍等 2 秒再打开。
//  12.17.17：版本号跟着插件。解开后仍等 2 秒再打开。
//  12.17.16：版本号跟着插件。解开后仍等 2 秒再打开。
//  12.17.15：版本号跟着插件。解开后仍等 2 秒再打开。
//  12.17.14：版本号跟着插件。解开后仍等 2 秒再打开。
//  12.17.13：版本号跟着插件。解开后仍等 2 秒再打开。
//  12.17.12：版本号跟着插件。解开后仍等 2 秒再打开。
//  12.17.11：版本号跟着插件。解开后仍等 2 秒再打开。
//  12.17.10：版本号跟着插件。灰层在插件里拿掉。解开后仍等 2 秒再打开。
//  12.17.09：解开后立刻打开，不再多等那 2 秒。
//  12.17.08：确认解锁后再等 2 秒才打开。
//  12.17.07：亮屏后等 2 秒再解锁，解开后再等 1 秒才打开，避免亮得太快卡住。
//  12.17.06：定时行改写系统版本、解锁前后的 isUILocked、有没有打开极速。没解锁就不打开。
//  12.17.05：到点由系统后台发 com.bds.wakeopen。亮屏、解锁、打开改到只注入 SpringBoard 的插件里。定时行分开写这四项。
//  12.17.02：改回手机用户 uiopen 网址。锁屏会亮，并弹出「在百度中打开？」。
//  12.17.01：先发 HOME 点亮屏幕，再按包名打开。
//  12.16.16：打开请求改到手机用户里发。12.16.15 只挪了点亮函数，打开仍在 root。
//  12.16.15：锁屏点亮改到手机用户里做。root 里点亮，这台手机锁屏时不认。
//  12.16.03：锁屏到点按包名直接打开极速，不再走会弹出「在百度中打开？」的网址。
//  12.16.13：系统后台要用 root 登记。管理器自己调 launchctl 会被拒绝，定时页把拒绝原因写出来。
//  12.16.12：后台程序跟管理器放在同一目录。RootHide 上 /var/jb 从管理器里看不见，不能只找那一条。
//  12.16.11：系统后台不再被卸掉。定时页写出「系统后台在跑」才表示息屏和退到桌面也会打开。
//  12.16.10：定时后台改由系统拉起。管理器退到后台或锁屏后仍会点亮屏幕并打开极速。
//  12.16.09：定时改成四个数字框，中间只留冒号。保存后可以退到桌面，到点由后台打开。
//  12.16.08：到点用 baiduboxlite:// 打开极速，命令没成功就不记成已打开。每次保存各开一次，同一天再保存就按新的时间再开。
//  12.16.07：保存后按钮变成灰色「已保存」。管理器自己每 5 秒看时间并打开极速，不单靠外部后台。
//  12.16.06：时间打 2030 自动变成 20:30。打开管理器就会拉起后台，不再提示重装。
//  12.16.05：定时启动改成输入时间范围，范围内随机一个时刻打开，并记下实际启动的年月日时分。
//  12.16.04：定时启动改为安装后拉起后台，到点用手机用户打开极速。上一版后台经常没启动，时间过了不会补开。
//  12.16.03：管理器增加定时启动。打开后设定开始和结束时间，到点由后台打开百度极速，屏幕会亮。结束时间到了不关 App。打开的是当前容器。
//  12.16.02：同步插件版本号 12.16.02。登录建档继续用 12.15.01 的 deviceName，不用 12.15.02 的回滚。管理器功能没变。
//  12.15.02：同步插件版本号 12.15.02（紧急止血回滚 Passport di 纯 ASCII + 王级自检新增 SAPI di 槽位透视）。
//  12.15.01：同步插件版本号 12.15.01（设备名池扩容 5.5 万+、分页面无缝弹窗、原生类名视频广告 8–15s、视频/小说手动切换+封面左滑、上滑回正）。
//  12.14.04：同步插件版本号 12.14.04（登录设备名改读 deviceName + MIB sysctl + systemUptime/时区修复 + NSURL/CPU/低电量补齐 + 拟人 UITouch 点击）。
//  12.14.03：同步插件版本号 12.14.03（登录态智能自动进视频 + CoreMotion 被动探针）。
//  12.14.02：新增「二、中级 · 音量与屏幕亮度伪装」开关，同步插件版本号 12.14.02（含启动自动关签到进视频与 WKWebView window.screen 对齐）。
//  12.14.01：新增「二、中级 · 传感器拟人微晃」开关与 64 位独立 sensorSeed 生成，同步插件版本号 12.14.01。
//  12.13.11：插件 M 全覆盖 8 类广告、1–5s 直接关/滑走并避开立即打开/再看一次；管理器仅同步版本号。
//  12.13.10：插件 M 新增广告页自然停留 8–15s（倒计时播完后再停 2–4s）；管理器仅同步版本号。
//  12.13.09：插件 M 巡检改为 2 秒单遍扫描省电优化 + 回滑默认 2%；管理器仅同步版本号。
//  12.13.08：插件 M 左侧悬浮球改为固定锁死防误触乱跑；管理器仅同步版本号。
//  12.13.07：插件 M 新增小说自动翻页（自动识别阅读页/严避底部广告）+ 安全自动关闭小说充值/买断弹窗；管理器仅同步版本号。
//  12.13.06：插件 M 左侧悬浮球默认位置精准对齐 XingLanSwipe 原版（+68.5pt / 61.8%）；管理器仅同步版本号。
//  12.13.05：插件 M 自动上滑启动即默认开启、上移悬浮球、逐层连续返回、敏感页安全盾及默认 90-150s/120-240s；管理器仅同步版本号。
//  12.13.04：插件 M 左侧固定悬浮球 1:1 对齐 XingLanSwipe（54pt/左5中+68.5/红开绿停）；管理器无功能改动，同步版本号。
//  12.13.03：插件 M 修复自动上滑拖拽回调、深层列表查找与计时自愈；管理器无功能改动，同步版本号。
//  12.13.02：插件 M 新增全新独立视频页自动上滑引擎与左侧固定「开/停」悬浮球；管理器无功能改动，同步版本号。
//  12.13.01：插件 M 已彻底移除旧版自动上滑引擎与参数页；管理器无功能改动，同步版本号。
//  12.08.02：插件自检增加「屏幕网址 ua/cua」对照行。管理器仍无功能改动，只升版本号。
//  12.08.01 后补说明（给后续维护看）：
//    插件 M 已并入「屏幕网址 ua/cua 像素改写」（来自 inapp-shot 12.10.02）。
//    管理器这边没有对应逻辑改动：总一键本来就会写定向屏幕像素并打开
//    spoofBaiduTargetedScreen；注入新 dylib 后读同一份配置即可。
// ============================================================================

#import <Foundation/Foundation.h>
#import <stdlib.h>
#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <limits.h>
#import <notify.h>
#import <objc/message.h>
#import <stdio.h>
#import <signal.h>
#import <spawn.h>
#import <stdlib.h>
#import <sys/file.h>
#import <sys/stat.h>
#import <sys/wait.h>
#import <unistd.h>
extern char **environ;
#import "../Shared/BDSSettingsUI.h"
#import "../Shared/BDSLaunchState.h"

static NSString * const BDSBaiduBundleID = @"com.baidu.BaiduMobileInfo";
static NSString * const BDSConfigFileName = @"bdspoofer_config.plist";

typedef NS_ENUM(NSInteger, BDSCraneContainerPathType) {
    BDSCraneContainerPathTypeApp = 0,
    BDSCraneContainerPathTypeGroup = 1,
    BDSCraneContainerPathTypePlugin = 2,
};

@interface CraneManager : NSObject
+ (instancetype)sharedManager;
- (BOOL)isApplicationSupportedByCrane:(NSString *)applicationID;
- (NSArray *)containerIdentifiersOfApplicationWithIdentifier:(NSString *)applicationID;
- (NSString *)activeContainerIdentifierForApplicationWithIdentifier:(NSString *)applicationID;
- (NSString *)displayNameForContainerWithIdentifier:(NSString *)containerID
                             ofApplicationWithIdentifier:(NSString *)applicationID
                                   shouldUseShortVersion:(BOOL)shortVersion;
- (void)enumerate:(void (^)(BDSCraneContainerPathType type, NSString *identifier, NSString *path))block
        pathsAssociatedToContainerWithIdentifier:(NSString *)containerID
                          ofApplicationWithIdentifier:(NSString *)applicationID;
- (NSDictionary *)pathsAssociatedToContainerWithIdentifier:(NSString *)containerID
                            ofApplicationWithIdentifier:(NSString *)applicationID;
@end

@interface BDSClockSlotsView : UIView <UIKeyInput>
@property(nonatomic, copy) void (^onChanged)(void);
@property(nonatomic, copy) void (^onFinishEditing)(void);
- (void)setStartHour:(NSInteger)sh startMinute:(NSInteger)sm endHour:(NSInteger)eh endMinute:(NSInteger)em;
- (NSString *)formattedRangeString;
- (BOOL)isRangeValidWithMessage:(NSString **)messageOut;
@end

@interface BDSLaunchSchedulePage : UITableViewController
@property(nonatomic, strong) UISwitch *enabledSwitch;
@property(nonatomic, strong) UISwitch *closeEnabledSwitch;
@property(nonatomic, strong) UILabel *statusLabel;
@property(nonatomic, strong) BDSClockSlotsView *clockSlots;
@property(nonatomic, strong) UITextField *minDurationField;
@property(nonatomic, strong) UITextField *maxDurationField;
@property(nonatomic, strong) NSTimer *recordTimer;
@property(nonatomic, strong) NSTimer *autoSaveTimer;
@end

@interface LSApplicationProxy : NSObject
+ (instancetype)applicationProxyForIdentifier:(NSString *)applicationIdentifier;
@property(nonatomic, readonly) NSURL *dataContainerURL;
@end

#pragma mark - 一、机型与系统资料池

static NSDictionary *BDSDevice(NSString *name, NSString *machine, NSString *model,
                               NSInteger width, NSInteger height,
                               NSInteger nativeWidth, NSInteger nativeHeight,
                               NSInteger scale, NSInteger memory,
                               NSArray<NSNumber *> *disks, NSString *minimumOS,
                               NSInteger maximumMajor) {
    return @{
        @"name": name, @"machine": machine, @"model": model,
        @"width": @(width), @"height": @(height),
        @"nativeWidth": @(nativeWidth), @"nativeHeight": @(nativeHeight),
        @"scale": @(scale), @"memory": @(memory), @"disks": disks,
        @"minimumOS": minimumOS, @"maximumMajor": @(maximumMajor)
    };
}

static NSArray<NSDictionary *> *BDSDeviceProfiles(void) {
    static NSArray<NSDictionary *> *profiles;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        profiles = @[
            BDSDevice(@"iPhone 11", @"iPhone12,1", @"N104AP", 414, 896, 828, 1792, 2, 4096, @[@64,@128,@256], @"15.0", 26),
            BDSDevice(@"iPhone 11 Pro", @"iPhone12,3", @"D421AP", 375, 812, 1125, 2436, 3, 4096, @[@64,@256,@512], @"15.0", 26),
            BDSDevice(@"iPhone 11 Pro Max", @"iPhone12,5", @"D431AP", 414, 896, 1242, 2688, 3, 4096, @[@64,@256,@512], @"15.0", 26),
            BDSDevice(@"iPhone SE (2nd generation)", @"iPhone12,8", @"D79AP", 375, 667, 750, 1334, 2, 3072, @[@64,@128,@256], @"15.0", 26),
            BDSDevice(@"iPhone 12", @"iPhone13,2", @"D53gAP", 390, 844, 1170, 2532, 3, 4096, @[@64,@128,@256], @"15.0", 26),
            BDSDevice(@"iPhone 12 Pro", @"iPhone13,3", @"D53pAP", 390, 844, 1170, 2532, 3, 6144, @[@128,@256,@512], @"15.0", 26),
            BDSDevice(@"iPhone 12 Pro Max", @"iPhone13,4", @"D54pAP", 428, 926, 1284, 2778, 3, 6144, @[@128,@256,@512], @"15.0", 26),
            BDSDevice(@"iPhone 13", @"iPhone14,5", @"D17AP", 390, 844, 1170, 2532, 3, 4096, @[@128,@256,@512], @"15.0", 26),
            BDSDevice(@"iPhone 13 Pro", @"iPhone14,2", @"D63AP", 390, 844, 1170, 2532, 3, 6144, @[@128,@256,@512,@1024], @"15.0", 26),
            BDSDevice(@"iPhone 13 Pro Max", @"iPhone14,3", @"D64AP", 428, 926, 1284, 2778, 3, 6144, @[@128,@256,@512,@1024], @"15.0", 26),
            BDSDevice(@"iPhone 14", @"iPhone14,7", @"D27AP", 390, 844, 1170, 2532, 3, 6144, @[@128,@256,@512], @"16.0", 26),
            BDSDevice(@"iPhone 14 Pro", @"iPhone15,2", @"D73AP", 393, 852, 1179, 2556, 3, 6144, @[@128,@256,@512,@1024], @"16.0", 26),
            BDSDevice(@"iPhone 14 Pro Max", @"iPhone15,3", @"D74AP", 430, 932, 1290, 2796, 3, 6144, @[@128,@256,@512,@1024], @"16.0", 26),
            BDSDevice(@"iPhone 14 Plus", @"iPhone14,8", @"D28AP", 428, 926, 1284, 2778, 3, 6144, @[@128,@256,@512], @"16.0.2", 26),
            BDSDevice(@"iPhone 15", @"iPhone15,4", @"D37AP", 393, 852, 1179, 2556, 3, 6144, @[@128,@256,@512], @"17.0", 26),
            BDSDevice(@"iPhone 15 Plus", @"iPhone15,5", @"D38AP", 430, 932, 1290, 2796, 3, 6144, @[@128,@256,@512], @"17.0", 26),
            BDSDevice(@"iPhone 15 Pro", @"iPhone16,1", @"D83AP", 393, 852, 1179, 2556, 3, 8192, @[@128,@256,@512,@1024], @"17.0", 26),
            BDSDevice(@"iPhone 15 Pro Max", @"iPhone16,2", @"D84AP", 430, 932, 1290, 2796, 3, 8192, @[@256,@512,@1024], @"17.0", 26),
            BDSDevice(@"iPhone 16", @"iPhone17,3", @"D47AP", 393, 852, 1179, 2556, 3, 8192, @[@128,@256,@512], @"18.0", 26),
            BDSDevice(@"iPhone 16 Plus", @"iPhone17,4", @"D48AP", 430, 932, 1290, 2796, 3, 8192, @[@128,@256,@512], @"18.0", 26),
            BDSDevice(@"iPhone 16 Pro", @"iPhone17,1", @"D93AP", 402, 874, 1206, 2622, 3, 8192, @[@128,@256,@512,@1024], @"18.0", 26),
            BDSDevice(@"iPhone 16 Pro Max", @"iPhone17,2", @"D94AP", 440, 956, 1320, 2868, 3, 8192, @[@256,@512,@1024], @"18.0", 26),
            BDSDevice(@"iPhone 16e", @"iPhone17,5", @"V59AP", 390, 844, 1170, 2532, 3, 8192, @[@128,@256,@512], @"18.3.1", 26),
            BDSDevice(@"iPhone 17", @"iPhone18,3", @"V57AP", 402, 874, 1206, 2622, 3, 8192, @[@256,@512], @"26.0", 26),
            BDSDevice(@"iPhone 17 Pro", @"iPhone18,1", @"V53AP", 402, 874, 1206, 2622, 3, 12288, @[@256,@512,@1024], @"26.0", 26),
            BDSDevice(@"iPhone 17 Pro Max", @"iPhone18,2", @"V54AP", 440, 956, 1320, 2868, 3, 12288, @[@256,@512,@1024], @"26.0", 26),
            BDSDevice(@"iPhone 17e", @"iPhone18,5", @"V159AP", 390, 844, 1170, 2532, 3, 8192, @[@128,@256,@512], @"26.3.1", 26),
            BDSDevice(@"iPhone 18 Pro", @"iPhone19,2", @"V63AP", 402, 874, 1206, 2622, 3, 12288, @[@256,@512,@1024,@2048], @"27.0", 27),
            BDSDevice(@"iPhone 18 Pro Max", @"iPhone19,7", @"V64sAP", 440, 956, 1320, 2868, 3, 12288, @[@256,@512,@1024,@2048], @"27.0", 27),
        ];
    });
    return profiles;
}

static NSDictionary *BDSSystem(NSString *version, NSString *build) {
    return @{@"version": version, @"build": build};
}

static NSArray<NSDictionary *> *BDSSystemProfiles(void) {
    static NSArray<NSDictionary *> *profiles;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        profiles = @[
            BDSSystem(@"15.0", @"19A346"), BDSSystem(@"15.0.2", @"19A404"),
            BDSSystem(@"15.1.1", @"19B81"), BDSSystem(@"15.2.1", @"19C63"),
            BDSSystem(@"15.3", @"19D50"), BDSSystem(@"15.3.1", @"19D52"),
            BDSSystem(@"15.4", @"19E241"), BDSSystem(@"15.4.1", @"19E258"),
            BDSSystem(@"15.5", @"19F77"), BDSSystem(@"15.6", @"19G71"),
            BDSSystem(@"15.6.1", @"19G82"), BDSSystem(@"15.7", @"19H12"),
            BDSSystem(@"15.7.1", @"19H117"),
            BDSSystem(@"16.0", @"20A362"), BDSSystem(@"16.0.2", @"20A380"),
            BDSSystem(@"16.0.3", @"20A392"), BDSSystem(@"16.1", @"20B82"),
            BDSSystem(@"16.1.1", @"20B101"), BDSSystem(@"16.1.2", @"20B110"),
            BDSSystem(@"16.2", @"20C65"), BDSSystem(@"16.3", @"20D47"),
            BDSSystem(@"16.3.1", @"20D67"), BDSSystem(@"16.4", @"20E247"),
            BDSSystem(@"16.4.1", @"20E252"), BDSSystem(@"16.5", @"20F66"),
            BDSSystem(@"16.5.1", @"20F75"), BDSSystem(@"16.6", @"20G75"),
            BDSSystem(@"16.6.1", @"20G81"), BDSSystem(@"16.7", @"20H19"),
            BDSSystem(@"16.7.1", @"20H30"), BDSSystem(@"16.7.2", @"20H115"),
            BDSSystem(@"16.7.15", @"20H380"), BDSSystem(@"16.7.16", @"20H392"),
            BDSSystem(@"17.0", @"21A329"), BDSSystem(@"17.0.1", @"21A340"),
            BDSSystem(@"17.0.2", @"21A351"), BDSSystem(@"17.0.3", @"21A360"),
            BDSSystem(@"17.1", @"21B74"), BDSSystem(@"17.1.1", @"21B91"),
            BDSSystem(@"17.1.2", @"21B101"), BDSSystem(@"17.2", @"21C62"),
            BDSSystem(@"17.2.1", @"21C66"), BDSSystem(@"17.3", @"21D50"),
            BDSSystem(@"17.3.1", @"21D61"), BDSSystem(@"17.4", @"21E219"),
            BDSSystem(@"17.4.1", @"21E236"), BDSSystem(@"17.5", @"21F79"),
            BDSSystem(@"17.5.1", @"21F90"), BDSSystem(@"17.6", @"21G80"),
            BDSSystem(@"17.6.1", @"21G93"), BDSSystem(@"17.7", @"21H16"),
            BDSSystem(@"17.7.1", @"21H216"), BDSSystem(@"17.7.2", @"21H221"),
            BDSSystem(@"18.0", @"22A3354"), BDSSystem(@"18.0.1", @"22A3370"),
            BDSSystem(@"18.1", @"22B83"), BDSSystem(@"18.1.1", @"22B91"),
            BDSSystem(@"18.2", @"22C152"), BDSSystem(@"18.2.1", @"22C161"),
            BDSSystem(@"18.3", @"22D63"), BDSSystem(@"18.3.1", @"22D72"),
            BDSSystem(@"18.3.2", @"22D82"), BDSSystem(@"18.4", @"22E240"),
            BDSSystem(@"18.4.1", @"22E252"), BDSSystem(@"18.5", @"22F76"),
            BDSSystem(@"18.6", @"22G86"), BDSSystem(@"18.6.1", @"22G90"),
            BDSSystem(@"18.6.2", @"22G100"), BDSSystem(@"18.7", @"22H20"),
            BDSSystem(@"18.7.1", @"22H31"), BDSSystem(@"18.7.2", @"22H123"),
            BDSSystem(@"18.7.9", @"22H355"), BDSSystem(@"18.7.10", @"22H374"),
            BDSSystem(@"26.4.2", @"23E261"), BDSSystem(@"26.5", @"23F77"),
            BDSSystem(@"26.5.2", @"23F84"),             BDSSystem(@"26.6", @"23G71"),
            BDSSystem(@"26.6.1", @"23G83"),
            BDSSystem(@"27.0", @"24A437"), BDSSystem(@"27.0.1", @"24A446"),
            BDSSystem(@"27.2", @"24B119"), BDSSystem(@"27.2.1", @"24B156"),
        ];
    });
    return profiles;
}

static NSString *BDSRandomHex(NSUInteger count, BOOL uppercase) {
    static const char *hex = "0123456789abcdef";
    NSMutableString *value = [NSMutableString stringWithCapacity:count];
    for (NSUInteger i = 0; i < count; i++) {
        [value appendFormat:@"%c", hex[arc4random_uniform(16)]];
    }
    return uppercase ? value.uppercaseString : value;
}

static BOOL BDSVersionInRange(NSString *version, NSDictionary *device) {
    NSString *minimum = device[@"minimumOS"];
    NSInteger maximumMajor = [device[@"maximumMajor"] integerValue];
    if ([version compare:minimum options:NSNumericSearch] == NSOrderedAscending) return NO;
    if (version.integerValue > maximumMajor) return NO;

    NSString *machine = device[@"machine"];
    if ([version hasPrefix:@"16.7.15"] || [version hasPrefix:@"16.7.16"]) {
        return [machine hasPrefix:@"iPhone10,"];
    }
    if ([version hasPrefix:@"18.7.9"] || [version hasPrefix:@"18.7.10"]) {
        return [machine hasPrefix:@"iPhone11,"];
    }
    if (version.integerValue == 27 && ![machine hasPrefix:@"iPhone19,"]) return NO;
    if (version.integerValue == 26 && ![machine hasPrefix:@"iPhone12,"] &&
        ![machine hasPrefix:@"iPhone13,"] && ![machine hasPrefix:@"iPhone14,"] &&
        ![machine hasPrefix:@"iPhone15,"] && ![machine hasPrefix:@"iPhone16,"] &&
        ![machine hasPrefix:@"iPhone17,"] && ![machine hasPrefix:@"iPhone18,"]) {
        return NO;
    }
    return YES;
}

static NSDictionary *BDSRandomSystemForDevice(NSDictionary *device) {
    NSMutableDictionary<NSNumber *, NSMutableArray<NSDictionary *> *> *byMajor = [NSMutableDictionary dictionary];
    for (NSDictionary *profile in BDSSystemProfiles()) {
        NSString *version = profile[@"version"];
        if (!BDSVersionInRange(version, device)) continue;
        NSNumber *major = @(version.integerValue);
        if (!byMajor[major]) byMajor[major] = [NSMutableArray array];
        [byMajor[major] addObject:profile];
    }
    NSArray<NSNumber *> *majors = [[byMajor allKeys] sortedArrayUsingSelector:@selector(compare:)];
    if (!majors.count) return BDSSystemProfiles().firstObject;
    NSNumber *major = majors[arc4random_uniform((uint32_t)majors.count)];
    NSArray *versions = byMajor[major];
    return versions[arc4random_uniform((uint32_t)versions.count)];
}

#pragma mark - 二、配置生成（基础 / 高级 / 定向 / 总一键）

static NSDictionary *BDSDefaultConfig(void) {
    NSString *templatePath = [[NSBundle mainBundle] pathForResource:@"bdspoofer_config" ofType:@"plist"];
    NSDictionary *templateConfig = templatePath ? [NSDictionary dictionaryWithContentsOfFile:templatePath] : nil;
    return templateConfig ?: @{};
}

static NSDictionary *BDSRandomCarrier(void) {
    NSArray *carriers = @[
        @{@"carrierName": @"中国移动", @"mcc": @"460", @"mnc": @"00", @"isoCountryCode": @"cn"},
        @{@"carrierName": @"中国联通", @"mcc": @"460", @"mnc": @"01", @"isoCountryCode": @"cn"},
        @{@"carrierName": @"中国电信", @"mcc": @"460", @"mnc": @"03", @"isoCountryCode": @"cn"},
    ];
    return carriers[arc4random_uniform((uint32_t)carriers.count)];
}

typedef NS_ENUM(NSInteger, BDSRandomMode) {
    BDSRandomModeBasic = 0,
    BDSRandomModeAdvanced = 1,
    BDSRandomModeTargeted = 2,
    BDSRandomModeAll = 3,
};

static NSArray<NSString *> *BDSTargetedKeys(void) {
    return @[@"spoofBaiduTargetedSystem", @"spoofBaiduTargetedModel",
             @"spoofBaiduTargetedScreen", @"spoofBaiduTargetedUA",
             @"spoofBaiduTargetedPush"];
}

static NSArray<NSString *> *BDSTargetedNames(void) {
    return @[@"系统版本", @"机型标识", @"屏幕参数", @"User-Agent", @"Push参数"];
}

static void BDSSeedIdentityIfNeeded(NSMutableDictionary *config, BOOL force) {
    if(force || ![config[@"idfa"] length]) config[@"idfa"] = NSUUID.UUID.UUIDString.uppercaseString;
    if(force || ![config[@"idfv"] length]) config[@"idfv"] = NSUUID.UUID.UUIDString.uppercaseString;
    if(force || ![config[@"deviceID"] length]) config[@"deviceID"] = NSUUID.UUID.UUIDString.uppercaseString;
    if(force || ![config[@"cuid"] length]) config[@"cuid"] = BDSRandomHex(32, YES);
    if(force || ![config[@"utdid"] length]) config[@"utdid"] = BDSRandomHex(32, NO);
}

static NSMutableDictionary *BDSMergedConfig(NSDictionary *existing) {
    NSMutableDictionary *config=[BDSDefaultConfig() mutableCopy];
    if(existing.count) [config addEntriesFromDictionary:existing];
    BDSApplyInitialDefaults(config,existing);
    BDSKeepProxyHideOn(config, existing);
    return config;
}

// 系统版本同步到定向侧。规则必须与卐解 BDSBaiduSystemSyncValues 完全一致：
// UA 的 CPU 段由 tg_rewrite_ua 改写、读的是 targetedUASystemVersion，
// 这个键以前从没被写过，停在模板默认值 15.4.1，导致 UA 里出现与配置无关的系统号。
// 只写值，不打开任何定向开关。
static NSDictionary *BDSBaiduSystemSyncValues(NSDictionary *system) {
    if (![system isKindOfClass:NSDictionary.class]) return @{};
    NSString *ver = system[@"version"], *build = system[@"build"];
    if (![ver isKindOfClass:NSString.class] || !ver.length) return @{};
    NSMutableDictionary *values = [NSMutableDictionary dictionary];
    values[@"targetedSystemVersion"] = ver;
    values[@"targetedUASystemVersion"] = ver;
    if ([build isKindOfClass:NSString.class] && build.length) {
        values[@"targetedSystemBuild"] = build;
        values[@"targetedUASystemBuild"] = build;
    }
    return values;
}

// 屏幕参数同步到百度侧出口（只改 B 层，UIScreen 保持真机，界面不会错版）。
// 规则必须与卐解 BDSBaiduScreenSyncValues 完全一致：
// 写入定向屏幕键、打开 spoofBaiduTargetedScreen，并同时打开 spoofBaiduTargetedUA
// （让 UA 里 CPU 段的系统号跟上配置值，避免同段 UA 出现两个系统号）；
// 其余定向项目与开关一律不动。
static NSDictionary *BDSBaiduScreenSyncValues(NSDictionary *device) {
    if (![device isKindOfClass:NSDictionary.class]) return @{};
    NSNumber *w = device[@"width"], *h = device[@"height"], *scale = device[@"scale"];
    if (![w isKindOfClass:NSNumber.class] || ![h isKindOfClass:NSNumber.class] ||
        ![scale isKindOfClass:NSNumber.class]) return @{};
    NSNumber *nw = [device[@"nativeWidth"] isKindOfClass:NSNumber.class]
        ? device[@"nativeWidth"] : @(w.integerValue * scale.integerValue);
    NSNumber *nh = [device[@"nativeHeight"] isKindOfClass:NSNumber.class]
        ? device[@"nativeHeight"] : @(h.integerValue * scale.integerValue);
    NSString *machine = [device[@"machine"] isKindOfClass:NSString.class] ? device[@"machine"] : @"iPhone14,6";
    return @{
        @"targetedScreenHwMachine": machine,
        @"targetedScreenWidth": w,
        @"targetedScreenHeight": h,
        @"targetedScreenScale": scale,
        @"targetedNativeScreenWidth": nw,
        @"targetedNativeScreenHeight": nh,
        @"spoofBaiduTargetedScreen": @YES,
        @"spoofBaiduTargetedUA": @YES,
    };
}

static NSMutableDictionary *BDSCreateConfigForDevice(NSDictionary *existing,
                                                       NSDictionary *device,
                                                       BDSRandomMode mode,
                                                       NSSet<NSString *> *selectedTargetedKeys) {
    if (![device isKindOfClass:NSDictionary.class]) return nil;
    if (mode == BDSRandomModeTargeted && !selectedTargetedKeys.count) return nil;
    // 一键基础 / 总一键与极速里的 M 一样：只在已有文件上改，新容器不套用模板。
    BOOL isBasicOrAll = (mode == BDSRandomModeBasic || mode == BDSRandomModeAll);
    NSMutableDictionary *config = isBasicOrAll
        ? (existing.count ? [existing mutableCopy] : [NSMutableDictionary dictionary])
        : BDSMergedConfig(existing);

    NSDictionary *system = BDSRandomSystemForDevice(device);

    NSMutableDictionary *stamp = [@{
        @"configVersion": mode == BDSRandomModeAll ? @192 : @189,
        @"managerGeneratedAt": @([[NSDate date] timeIntervalSince1970]),
        @"managerProfileVersion": @103,
        @"managerRandomMode": mode == BDSRandomModeTargeted ? @"targeted" : (mode == BDSRandomModeAll ? @"all" : @"basic"),
    } mutableCopy];
    [config addEntriesFromDictionary:stamp];

    if (isBasicOrAll) {
        BDSMarkRandomModeRun(config, @"basic");
        NSArray *disks = device[@"disks"];
        if (![disks isKindOfClass:NSArray.class] || !disks.count) return nil;
        NSNumber *disk = disks[arc4random_uniform((uint32_t)disks.count)];
        // 设备名按真人习惯随机，规则与卐解 BDSRandomDeviceName 一致。
        // 原来用 "iPhone-" + 6 位十六进制，是明显的程序生成特征。
        NSString *deviceName = BDSRandomDeviceNameForModel(device[@"name"]);
        [config addEntriesFromDictionary:@{
            @"deviceProfileName": device[@"name"],
            @"deviceModel": @"iPhone",
            @"marketingModel": @"iPhone",
            @"systemVersion": system[@"version"],
            @"systemBuild": system[@"build"],
            @"kernOSVersion": system[@"build"],
            @"hwMachine": device[@"machine"],
            @"hwModel": device[@"model"],
            @"memorySize": device[@"memory"],
            @"diskSize": disk,
            @"deviceName": deviceName,
            @"kernHostname": deviceName,
            @"screenWidth": device[@"width"],
            @"screenHeight": device[@"height"],
            @"screenScale": device[@"scale"],
            @"nativeScreenWidth": device[@"nativeWidth"],
            @"nativeScreenHeight": device[@"nativeHeight"],
            @"bootTimeOffsetSeconds": @(86400 + arc4random_uniform(7 * 86400)),
        }];
        // Wi-Fi 名字和路由器厂商成套。运营商跟这张卡走，不在这里另抽。
        NSDictionary *wifi = BDSRandomWiFiPair();
        config[@"wifiSSID"] = wifi[@"ssid"];
        config[@"wifiBSSID"] = wifi[@"bssid"];
        config[@"diskFreePercent"] = @(BDSRandomDiskFreePercent());
        NSArray<NSArray<NSDictionary *> *> *groups = BDSSettingGroups();
        for (NSString *key in BDSFirstEnabledKeys(groups[0], 6)) config[key] = @YES;
        for (NSString *key in BDSFirstEnabledKeys(groups[1], 3)) config[key] = @YES;
        for (NSDictionary *item in groups[1]) {
            if (![item[@"off"] boolValue] && !config[item[@"key"]]) config[item[@"key"]] = @NO;
        }
        for (NSString *key in BDSFirstEnabledKeys(groups[2], 15)) config[key] = @YES;
        for (NSDictionary *item in groups[2]) {
            if (![item[@"off"] boolValue] && !config[item[@"key"]]) config[item[@"key"]] = @NO;
        }
        config[@"sensorSeed"] = BDSRandomSensorSeedHex();
        config[@"spoofProxyDetection"] = @YES;
        config[@"proxyHideDefaultOn"] = @YES;
        // 屏幕参数同步到百度侧出口（只改 B 层，UIScreen 保持真机，界面不会错版）。
        // 必须放在上面开关组循环之后：spoofBaiduTargetedScreen 落在 groups[1] 的
        // i>=3 档，写在循环之前会被那个 @NO 循环覆盖掉。
        // 规则与卐解 BDSBaiduScreenSyncValues 完全一致，只打开定向屏幕这一个子开关。
        [config addEntriesFromDictionary:BDSBaiduScreenSyncValues(device)];
        // 系统版本同步到定向侧：UA 的 CPU 段由 tg_rewrite_ua 改写、读的是
        // targetedUASystemVersion，而这个键以前从没被写过，停在模板默认值 15.4.1，
        // 导致 UA 里出现 15_1 与配置值不一致。规则与卐解 BDSBaiduSystemSyncValues 一致。
        [config addEntriesFromDictionary:BDSBaiduSystemSyncValues(system)];
    } else {

        BDSMarkRandomModeRun(config, @"targeted");
        config[@"spoofBaiduTargeted"] = @YES;
        for (NSString *key in BDSTargetedKeys()) config[key] = @([selectedTargetedKeys containsObject:key]);
        config[@"targetedGeneratedAt"] = @([[NSDate date] timeIntervalSince1970]);
        if ([selectedTargetedKeys containsObject:@"spoofBaiduTargetedSystem"]) {

            config[@"targetedSystemVersion"] = system[@"version"];
            config[@"targetedSystemBuild"] = system[@"build"];
        }
        if ([selectedTargetedKeys containsObject:@"spoofBaiduTargetedModel"]) {
            config[@"targetedDeviceProfileName"] = device[@"name"];
            config[@"targetedHwMachine"] = device[@"machine"];
            config[@"targetedHwModel"] = device[@"model"];
        }
        if ([selectedTargetedKeys containsObject:@"spoofBaiduTargetedScreen"]) {

            config[@"targetedScreenHwMachine"] = device[@"machine"];
            config[@"targetedScreenWidth"] = device[@"width"];
            config[@"targetedScreenHeight"] = device[@"height"];
            config[@"targetedScreenScale"] = device[@"scale"];
            config[@"targetedNativeScreenWidth"] = device[@"nativeWidth"];
            config[@"targetedNativeScreenHeight"] = device[@"nativeHeight"];
        }
        if ([selectedTargetedKeys containsObject:@"spoofBaiduTargetedUA"]) {
            config[@"targetedUASystemVersion"] = system[@"version"];
            config[@"targetedUASystemBuild"] = system[@"build"];
        }
        if ([selectedTargetedKeys containsObject:@"spoofBaiduTargetedPush"]) {
            config[@"targetedPushDeviceProfileName"] = device[@"name"];
            config[@"targetedPushHwMachine"] = device[@"machine"];
            config[@"targetedPushHwModel"] = device[@"model"];
        }
    }

    return config;
}

// 先抽段：192.168 占一半，10 和 172.16–31 各占四分之一。段里再均匀抽一个地址。主机号 1–254。
static NSString *BDSRandomPrivateIPv4(void) {
    const uint32_t n10 = 256u * 256u * 254u;
    const uint32_t n172 = 16u * 256u * 254u;
    const uint32_t n192 = 256u * 254u;
    uint32_t band = arc4random_uniform(4u);
    uint32_t pick;
    unsigned a, b, c, d;
    if (band == 0) {
        pick = arc4random_uniform(n10);
        a = 10;
        b = pick / (256u * 254u);
        uint32_t rem = pick % (256u * 254u);
        c = rem / 254u;
        d = (rem % 254u) + 1u;
    } else if (band == 1) {
        pick = arc4random_uniform(n172);
        a = 172;
        b = 16u + pick / (256u * 254u);
        uint32_t rem = pick % (256u * 254u);
        c = rem / 254u;
        d = (rem % 254u) + 1u;
    } else {
        pick = arc4random_uniform(n192);
        a = 192;
        b = 168;
        c = pick / 254u;
        d = (pick % 254u) + 1u;
    }
    return [NSString stringWithFormat:@"%u.%u.%u.%u", a, b, c, d];
}

static NSMutableDictionary *BDSCreateRandomConfig(NSDictionary *existing,
                                                   BDSRandomMode mode,
                                                   NSSet<NSString *> *selectedTargetedKeys) {
    if (mode == BDSRandomModeAdvanced) {
        NSMutableDictionary *config = BDSMergedConfig(existing);
        config[@"managerGeneratedAt"] = @([[NSDate date] timeIntervalSince1970]);
        config[@"managerProfileVersion"] = @103;
        config[@"managerRandomMode"] = @"advanced";
        BDSMarkRandomModeRun(config, @"advanced");
        // 与插件“一键高级”一致：只更换五个长期身份值，所有参数和开关保持原状态。
        BDSSeedIdentityIfNeeded(config, YES);
        return config;
    }
    // iPhone SE2 保留在机型池里，但不参与抽取，与卐解 BDSRandomEligibleProfiles 一致。
    NSMutableArray<NSDictionary *> *devices = [NSMutableArray array];
    for (NSDictionary *device in BDSDeviceProfiles()) {
        if ([device[@"machine"] isEqualToString:@"iPhone12,8"]) continue;
        [devices addObject:device];
    }
    if (mode == BDSRandomModeBasic || mode == BDSRandomModeAll) {
        NSString *current = [existing[@"hwMachine"] isKindOfClass:NSString.class] ? existing[@"hwMachine"] : @"";
        if (current.length) {
            [devices filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSDictionary *device, NSDictionary *bindings) {
                (void)bindings;
                return ![device[@"machine"] isEqual:current];
            }]];
        }
    }
    if (!devices.count) return nil;
    NSDictionary *device = devices[arc4random_uniform((uint32_t)devices.count)];
    NSMutableDictionary *config = BDSCreateConfigForDevice(existing, device, mode, selectedTargetedKeys);
    if (mode == BDSRandomModeAll && config) {
        BDSMarkRandomModeRun(config, @"advanced");
        config[@"spoofBaiduTargeted"] = @NO;
        config[@"spoofBaiduTargetedSystem"] = @NO;
        config[@"spoofBaiduTargetedModel"] = @NO;
        config[@"spoofBaiduTargetedPush"] = @NO;
        config[@"cashBlockDefault192"] = @YES;
        config[@"blockStatCashTelemetry"] = @YES;
        config[@"idfa"] = NSUUID.UUID.UUIDString.uppercaseString;
        config[@"idfv"] = NSUUID.UUID.UUIDString.uppercaseString;
        config[@"deviceID"] = NSUUID.UUID.UUIDString.uppercaseString;
        config[@"utdid"] = BDSRandomHex(32, NO);
        [config removeObjectForKey:@"cuid"];
        [config removeObjectForKey:@"spoofStatCash"];
        config[@"localIP"] = BDSRandomPrivateIPv4();
        config[@"cuidIsolation"] = @YES;
        config[@"cuidOff112404"] = @YES;
        for (NSString *slot in BDSCuidSlotKeys()) config[BDSCuidChildKeyForSlot(slot)] = @YES;
    }
    return config;
}

#pragma mark - 三、Crane 动态库加载与安全探针

static NSString *gCraneLoadDetail;

static void BDSAddCraneCandidate(NSMutableOrderedSet<NSString *> *candidates, NSString *path) {
    if (path.length) [candidates addObject:path];
}

static void BDSAddCraneCandidateFromAppPath(NSMutableOrderedSet<NSString *> *candidates,
                                            NSString *appPath) {
    if (!appPath.length) return;
    NSRange marker = [appPath rangeOfString:@"/Applications/" options:NSBackwardsSearch];
    if (marker.location == NSNotFound) return;
    NSString *jailbreakRoot = [appPath substringToIndex:marker.location];
    BDSAddCraneCandidate(candidates,
        [jailbreakRoot stringByAppendingPathComponent:@"usr/lib/libcrane.dylib"]);
}

static void *BDSLoadCraneLibrary(void) {
    static void *cachedHandle;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSMutableOrderedSet<NSString *> *candidates = [NSMutableOrderedSet orderedSet];

        // RootHide registers jailbreak apps using their randomized physical jbroot path.
        // Derive the matching usr/lib from our own bundle before trying generic paths.
        NSString *bundlePath = NSBundle.mainBundle.bundlePath;
        BDSAddCraneCandidateFromAppPath(candidates, bundlePath);
        char resolved[PATH_MAX] = {0};
        if (realpath(bundlePath.fileSystemRepresentation, resolved)) {
            BDSAddCraneCandidateFromAppPath(candidates, [NSString stringWithUTF8String:resolved]);
        }

        BDSAddCraneCandidate(candidates, @"@rpath/libcrane.dylib");
        BDSAddCraneCandidate(candidates, @"libcrane.dylib");
        BDSAddCraneCandidate(candidates, @"/usr/lib/libcrane.dylib");
        BDSAddCraneCandidate(candidates, @"/var/jb/usr/lib/libcrane.dylib");
        // The cracked RootHide build keeps a stable package mirror; use it only as a fallback.
        BDSAddCraneCandidate(candidates, @"/var/mobile/Library/pkgmirror/usr/lib/libcrane.dylib");

        NSMutableArray<NSString *> *errors = [NSMutableArray array];
        for (NSString *candidate in candidates) {
            dlerror();
            void *handle = dlopen(candidate.fileSystemRepresentation, RTLD_NOW | RTLD_GLOBAL);
            if (handle) {
                cachedHandle = handle;
                gCraneLoadDetail = [NSString stringWithFormat:@"已加载：%@", candidate];
                break;
            }
            const char *error = dlerror();
            if (error) [errors addObject:[NSString stringWithFormat:@"%@：%s", candidate, error]];
        }
        if (!cachedHandle) {
            NSString *lastError = errors.lastObject ?: @"dlopen 没有返回具体错误";
            gCraneLoadDetail = [NSString stringWithFormat:@"App：%@\n%@", bundlePath, lastError];
        }
    });
    return cachedHandle;
}

static int gBDSCraneProbe = -1;
static BOOL gBDSDidAttemptCraneLoad = NO;

static BOOL BDSCraneChildSurvived(void) {
    if (gBDSCraneProbe >= 0) return gBDSCraneProbe == 1;
    NSString *path = NSBundle.mainBundle.executablePath;
    if (!path.length) {
        gBDSCraneProbe = 1;
        return YES;
    }
    int count = 0;
    while (environ[count]) count++;
    char **envp = calloc((size_t)count + 2, sizeof(char *));
    if (!envp) return YES;
    for (int i = 0; i < count; i++) envp[i] = environ[i];
    envp[count] = "BDS_CRANE_PROBE=1";
    pid_t pid = 0;
    char *argv[] = {(char *)path.fileSystemRepresentation, NULL};
    int rc = posix_spawn(&pid, path.fileSystemRepresentation, NULL, NULL, argv, envp);
    free(envp);
    if (rc != 0 || pid <= 0) {
        gBDSCraneProbe = 1;
        return YES;
    }
    int status = 0;
    for (int waited = 0; waited < 30; waited++) {
        pid_t got = waitpid(pid, &status, WNOHANG);
        if (got == pid) {
            BOOL ok = WIFEXITED(status) && WEXITSTATUS(status) == 0;
            gBDSCraneProbe = ok ? 1 : 0;
            return ok;
        }
        if (got < 0) {
            gBDSCraneProbe = 0;
            return NO;
        }
        usleep(100000);
    }
    kill(pid, SIGKILL);
    waitpid(pid, &status, 0);
    gBDSCraneProbe = 0;
    return NO;
}

#pragma mark - 四、管理器主界面（容器列表 + 总一键 + 六级功能分区）

@interface BDSManagerViewController : UITableViewController
@property(nonatomic, strong) CraneManager *crane;
@property(nonatomic, strong) NSArray<NSDictionary *> *containers;
@property(nonatomic, strong) NSMutableSet<NSString *> *selectedContainerIDs;
@property(nonatomic, copy) NSString *displayCurrentContainerID;
@property(nonatomic, copy) NSString *baiduBaseDataPath;
@property(nonatomic, strong) UILabel *statusLabel;
@property(nonatomic, strong) NSMutableSet<NSString *> *targetedSelectionKeys;
- (void)randomizeAllForSelectedContainers;
- (void)randomizeBasicForSelectedContainers;
- (void)showTierDetail:(NSDictionary *)tier;
- (void)showAssociationSettings;
- (void)showCuidSettings;
- (void)restoreSafeSettings;
- (void)clearPushIdentityForSelectedContainers;
- (void)showLaunchSchedule;
- (NSString *)launchScheduleSummary;
- (BOOL)saveSwitchChanges:(NSDictionary *)changes;
- (NSDictionary *)selectedSwitchConfiguration;
- (void)randomizeAdvancedForSelectedContainers;
- (void)randomizeTargetedForSelectedContainers;
- (void)applySelectedContainersWithMode:(BDSRandomMode)mode;
- (void)reloadContainersShowingErrors:(BOOL)showErrors;
@end

static NSString *BDSContainerSummary(NSDictionary *config) {
    if (![config isKindOfClass:NSDictionary.class]) return @"尚未写入参数";
    NSMutableString *summary = [NSMutableString string];
    if (BDSRandomModeWasRun(config, @"basic")) {
        [summary appendFormat:@"基础（已随机）：%@ · iOS %@",
            config[@"deviceProfileName"] ?: config[@"hwMachine"] ?: @"未知机型",
            config[@"systemVersion"] ?: @"未知"];
    } else {
        [summary appendString:@"基础：未随机"];
    }
    [summary appendFormat:@"\n高级：%@",
        BDSRandomModeWasRun(config, @"advanced") ? @"已随机" : @"未随机"];
    if (BDSRandomModeWasRun(config, @"targeted")) {
        NSMutableArray<NSString *> *targeted = [NSMutableArray array];
        if ([config[@"spoofBaiduTargetedModel"] boolValue]) {
            [targeted addObject:config[@"targetedDeviceProfileName"] ?: config[@"targetedHwMachine"] ?: @"未知机型"];
        }
        if ([config[@"spoofBaiduTargetedSystem"] boolValue]) {
            [targeted addObject:[NSString stringWithFormat:@"iOS %@", config[@"targetedSystemVersion"] ?: @"未知"]];
        }
        if (!targeted.count) [targeted addObject:@"已保存定向参数"];
        [summary appendFormat:@"\n定向（已随机）：%@%@",
            [targeted componentsJoinedByString:@" · "],
            [config[@"spoofBaiduTargeted"] boolValue] ? @"" : @" · 当前关闭"];
    } else {
        [summary appendString:@"\n定向：未随机"];
    }
    return summary;
}

static NSString *BDSCleanContainerDisplayName(NSString *name, NSString *fallback) {
    NSString *clean = name.length ? name : fallback;
    clean = [clean stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    for (NSString *suffix in @[@"（默认）", @"(默认)", @"（Default）", @"(Default)"]) {
        if ([clean hasSuffix:suffix] && ![clean isEqualToString:suffix]) {
            clean = [clean substringToIndex:clean.length-suffix.length];
            clean = [clean stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            break;
        }
    }
    return clean.length ? clean : fallback;
}

static BOOL BDSContainerHasDefaultMarker(NSString *name) {
    NSString *candidate=[name stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    for(NSString *suffix in @[@"（默认）", @"(默认)", @"（Default）", @"(Default)"]) {
        if([candidate hasSuffix:suffix] && candidate.length>suffix.length) return YES;
    }
    return NO;
}

static NSString *BDSTargetedResultDetail(NSDictionary *config, NSSet<NSString *> *selection) {
    NSMutableArray<NSString *> *lines = [NSMutableArray array];
    if ([selection containsObject:@"spoofBaiduTargetedModel"]) {
        [lines addObject:[NSString stringWithFormat:@"定向机型：%@（%@ / %@）",
            config[@"targetedDeviceProfileName"] ?: @"未知机型",
            config[@"targetedHwMachine"] ?: @"未知",
            config[@"targetedHwModel"] ?: @"未知"]];
    }
    if ([selection containsObject:@"spoofBaiduTargetedSystem"]) {
        [lines addObject:[NSString stringWithFormat:@"定向系统：iOS %@（%@）",
            config[@"targetedSystemVersion"] ?: @"未知",
            config[@"targetedSystemBuild"] ?: @"未知"]];
    }
    if ([selection containsObject:@"spoofBaiduTargetedScreen"]) {
        [lines addObject:[NSString stringWithFormat:@"定向屏幕：%@×%@ @%@x，物理 %@×%@",
            config[@"targetedScreenWidth"] ?: @0,
            config[@"targetedScreenHeight"] ?: @0,
            config[@"targetedScreenScale"] ?: @0,
            config[@"targetedNativeScreenWidth"] ?: @0,
            config[@"targetedNativeScreenHeight"] ?: @0]];
    }
    if ([selection containsObject:@"spoofBaiduTargetedUA"]) {
        [lines addObject:[NSString stringWithFormat:@"定向 User-Agent：iOS %@（%@）",
            config[@"targetedUASystemVersion"] ?: @"未知",
            config[@"targetedUASystemBuild"] ?: @"未知"]];
    }
    if ([selection containsObject:@"spoofBaiduTargetedPush"]) {
        [lines addObject:[NSString stringWithFormat:@"定向 Push：%@（%@）",
            config[@"targetedPushDeviceProfileName"] ?: @"未知机型",
            config[@"targetedPushHwMachine"] ?: @"未知"]];
    }
    return [lines componentsJoinedByString:@"\n"];
}

static BOOL BDSWriteContainerConfig(NSString *path, NSDictionary *config) {
    if(!path.length || !config.count) return NO;
    NSFileManager *fm=NSFileManager.defaultManager;
    NSError *error=nil;
    if(![fm createDirectoryAtPath:path.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0755} error:&error]) return NO;
    NSData *data=[NSPropertyListSerialization dataWithPropertyList:config format:NSPropertyListXMLFormat_v1_0 options:0 error:&error];
    if(!data || ![data writeToFile:path options:NSDataWritingAtomic error:&error]) return NO;
    [fm setAttributes:@{NSFilePosixPermissions:@0644} ofItemAtPath:path error:nil];
    return [[NSDictionary dictionaryWithContentsOfFile:path] isEqualToDictionary:config];
}

static void BDSStartLaunchTicker(void);

@implementation BDSManagerViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"卍解 12.20.09";
    if (@available(iOS 15.0, *)) {
        self.tableView.sectionHeaderTopPadding = 0;
    }
    BDSStartLaunchTicker();
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [weakSelf refreshLaunchRow];
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [weakSelf refreshLaunchRow];
    });
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;
    self.selectedContainerIDs = [NSMutableSet set];
    self.targetedSelectionKeys = [NSMutableSet set];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 64.0;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(reloadContainers)];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(reloadVisibleContainers)
                                                 name:UIApplicationDidBecomeActiveNotification
                                               object:nil];
    [self buildHeaderAndFooter];
    self.containers = @[];
    dispatch_async(dispatch_get_main_queue(), ^{
        [self reloadContainers];
    });
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (self.viewLoaded && gBDSDidAttemptCraneLoad) [self reloadContainersShowingErrors:NO];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)reloadVisibleContainers {
    if (!self.isViewLoaded || !self.view.window) return;
    BDSStartLaunchTicker();
    [self reloadContainersShowingErrors:NO];
}

- (void)refreshLaunchRow {
    if (!self.isViewLoaded || self.tableView.numberOfSections < 2) return;
    [self.tableView reloadSections:[NSIndexSet indexSetWithIndex:1] withRowAnimation:UITableViewRowAnimationNone];
}

- (void)reloadContainers {
    gBDSCraneProbe = -1;
    [self reloadContainersShowingErrors:YES];
}

- (void)buildHeaderAndFooter {
    CGFloat width = CGRectGetWidth(self.tableView.bounds);
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 1)];
    self.tableView.tableHeaderView = header;

    // 底部只保留两个低频工具按钮：左「清除推送编号」、右「恢复安全」
    UIView *footer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 74)];
    NSArray *titles = @[@"清除推送编号", @"恢复安全"];
    NSArray *tags = @[@1005, @1004];
    NSArray *selectors = @[
        NSStringFromSelector(@selector(clearPushIdentityForSelectedContainers)),
        NSStringFromSelector(@selector(restoreSafeSettings)),
    ];
    for (NSUInteger i = 0; i < titles.count; i++) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
        button.tag = [tags[i] integerValue];
        button.layer.cornerRadius = 12;
        button.layer.masksToBounds = YES;
        button.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
        [button setTitleColor:UIColor.labelColor forState:UIControlStateNormal];
        [button setTitle:titles[i] forState:UIControlStateNormal];
        button.titleLabel.font = [UIFont boldSystemFontOfSize:15];
        button.titleLabel.adjustsFontSizeToFitWidth = YES;
        button.titleLabel.minimumScaleFactor = 0.72;
        [button addTarget:self action:NSSelectorFromString(selectors[i]) forControlEvents:UIControlEventTouchUpInside];
        [footer addSubview:button];
    }
    self.tableView.tableFooterView = footer;
    [self layoutFooterButtons];
}

- (void)layoutFooterButtons {
    UIView *footer = self.tableView.tableFooterView;
    if (!footer) return;
    CGFloat width = CGRectGetWidth(self.tableView.bounds);
    CGRect footerFrame = footer.frame;
    if (fabs(footerFrame.size.width - width) > 0.5) {
        footerFrame.size.width = width;
        footer.frame = footerFrame;
        self.tableView.tableFooterView = footer;
    }
    CGFloat sideInset = 18.0;
    CGFloat buttonWidth = MAX(0, CGRectGetWidth(footer.bounds) - sideInset * 2.0);
    CGFloat buttonHeight = 46.0;
    CGFloat pairGap = 10.0;
    CGFloat pairWidth = MAX(0, (buttonWidth - pairGap) / 2.0);
    [footer viewWithTag:1005].frame = CGRectMake(sideInset, 8, pairWidth, buttonHeight);
    [footer viewWithTag:1004].frame = CGRectMake(sideInset + pairWidth + pairGap, 8, pairWidth, buttonHeight);
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self layoutFooterButtons];
}

- (NSString *)appPathForContainerID:(NSString *)containerID {
    if (!containerID.length || !self.crane) return nil;
    __block NSString *appPath = nil;
    if ([self.crane respondsToSelector:@selector(enumerate:pathsAssociatedToContainerWithIdentifier:ofApplicationWithIdentifier:)]) {
        [self.crane enumerate:^(BDSCraneContainerPathType type, NSString *identifier, NSString *path) {
            if (!appPath && type == BDSCraneContainerPathTypeApp && path.length) appPath = [path copy];
        } pathsAssociatedToContainerWithIdentifier:containerID ofApplicationWithIdentifier:BDSBaiduBundleID];
    }
    if (appPath.length) return appPath;

    if ([self.crane respondsToSelector:@selector(pathsAssociatedToContainerWithIdentifier:ofApplicationWithIdentifier:)]) {
        NSDictionary *paths = [self.crane pathsAssociatedToContainerWithIdentifier:containerID
                                                    ofApplicationWithIdentifier:BDSBaiduBundleID];
        NSMutableArray<NSString *> *candidates = [NSMutableArray array];
        for (id value in paths.allValues) {
            if ([value isKindOfClass:NSString.class] && [value length]) [candidates addObject:value];
            if ([value isKindOfClass:NSArray.class]) {
                for (id nested in value) {
                    if ([nested isKindOfClass:NSString.class] && [nested length]) [candidates addObject:nested];
                }
            }
        }
        for (NSString *candidate in candidates) {
            if ([candidate containsString:@"/Data/Application/"] ||
                [candidate containsString:@"/Application Support/Crane/"]) return candidate;
        }
        if (candidates.count) return candidates.firstObject;
    }
    return nil;
}

- (NSString *)resolvedBaiduBaseDataPath {
    if (self.baiduBaseDataPath.length) return self.baiduBaseDataPath;

    Class proxyClass = NSClassFromString(@"LSApplicationProxy");
    if ([proxyClass respondsToSelector:@selector(applicationProxyForIdentifier:)]) {
        LSApplicationProxy *proxy = [(id)proxyClass applicationProxyForIdentifier:BDSBaiduBundleID];
        NSString *path = proxy.dataContainerURL.path;
        if (path.length) self.baiduBaseDataPath = path;
    }

    // Crane 1.3.14 stores non-default app containers below the real app data
    // root. Normalize a path returned by libCrane if LSApplicationProxy is not
    // available in this process.
    if (!self.baiduBaseDataPath.length) {
        NSArray *identifiers = [self.crane containerIdentifiersOfApplicationWithIdentifier:BDSBaiduBundleID] ?: @[];
        for (NSString *identifier in identifiers) {
            if (![identifier isKindOfClass:NSString.class] || !identifier.length) continue;
            NSString *candidate = [self appPathForContainerID:identifier];
            if (!candidate.length) continue;
            NSRange marker = [candidate rangeOfString:@"/Library/___Crane_Containers/"];
            if (marker.location != NSNotFound) {
                candidate = [candidate substringToIndex:marker.location];
            }
            if ([candidate containsString:@"/Containers/Data/Application/"]) {
                self.baiduBaseDataPath = candidate;
                break;
            }
        }
    }
    return self.baiduBaseDataPath;
}

- (NSString *)configPathForContainerID:(NSString *)containerID {
    NSString *basePath = [self resolvedBaiduBaseDataPath];
    if (!basePath.length || !containerID.length) return nil;

    NSString *containerPath = basePath;
    if (![containerID isEqualToString:@"DEFAULT"]) {
        containerPath = [[[basePath stringByAppendingPathComponent:@"Library"]
            stringByAppendingPathComponent:@"___Crane_Containers"]
            stringByAppendingPathComponent:containerID];
    }
    return [[containerPath stringByAppendingPathComponent:@"Documents"]
        stringByAppendingPathComponent:BDSConfigFileName];
}

- (void)reloadContainersShowingErrors:(BOOL)showErrors {
    self.baiduBaseDataPath = nil;
    gBDSDidAttemptCraneLoad = YES;
    if (!BDSCraneChildSurvived()) {
        self.containers = @[];
        [self.tableView reloadData];
        if (showErrors) {
            [self showMessage:@"这台手机的 Crane 一加载就退出" detail:@"管理器停在这个画面。这台手机上的 Crane 自己崩溃，所以打不开容器。"];
        }
        return;
    }
    void *handle = BDSLoadCraneLibrary();
    Class managerClass = NSClassFromString(@"CraneManager");
    if (!handle || !managerClass || ![managerClass respondsToSelector:@selector(sharedManager)]) {
        if (!showErrors) {
            [self.tableView reloadData];
            return;
        }
        self.containers = @[];
        [self.tableView reloadData];
        NSString *detail = [NSString stringWithFormat:
            @"没有找到兼容的 libcrane.dylib。请确认 Crane 1.3.14-6 已安装并已启用。\n\n%@",
            gCraneLoadDetail ?: @"没有加载诊断"];
        [self showMessage:@"无法加载 Crane" detail:detail];
        return;
    }

    self.crane = [managerClass sharedManager];
    if (![self.crane isApplicationSupportedByCrane:BDSBaiduBundleID]) {
        if (!showErrors) {
            [self.tableView reloadData];
            return;
        }
        self.containers = @[];
        [self.tableView reloadData];
        [self showMessage:@"百度尚未启用 Crane" detail:@"请先在 Crane 中为百度极速版创建至少一个容器。"];
        return;
    }

    NSArray *identifiers = [self.crane containerIdentifiersOfApplicationWithIdentifier:BDSBaiduBundleID] ?: @[];
    NSString *actuallyActiveID = [self.crane activeContainerIdentifierForApplicationWithIdentifier:BDSBaiduBundleID];
    NSString *configuredDefaultID = nil;
    NSString *systemDefaultID = nil;
    NSMutableArray *rows = [NSMutableArray array];
    for (id rawID in identifiers) {
        if (![rawID isKindOfClass:NSString.class] || ![rawID length]) continue;
        NSString *containerID = rawID;
        if([containerID.uppercaseString isEqualToString:@"DEFAULT"]) systemDefaultID=containerID;
        NSString *rawName = [self.crane displayNameForContainerWithIdentifier:containerID
                                                  ofApplicationWithIdentifier:BDSBaiduBundleID
                                                        shouldUseShortVersion:NO];
        NSString *shortName = [self.crane displayNameForContainerWithIdentifier:containerID
                                                    ofApplicationWithIdentifier:BDSBaiduBundleID
                                                          shouldUseShortVersion:YES];
        if(BDSContainerHasDefaultMarker(rawName) || BDSContainerHasDefaultMarker(shortName)) {
            configuredDefaultID=containerID;
        }
        NSString *name = BDSCleanContainerDisplayName(rawName.length ? rawName : shortName, containerID);
        NSString *path = [self configPathForContainerID:containerID];
        NSDictionary *config = path.length ? [NSDictionary dictionaryWithContentsOfFile:path] : nil;
        NSString *summary = BDSContainerSummary(config);
        [rows addObject:@{@"id": containerID, @"name": name ?: containerID,
                          @"summary": summary, @"path": path ?: @""}];
    }
    [rows sortUsingComparator:^NSComparisonResult(NSDictionary *left, NSDictionary *right) {
        return [left[@"name"] localizedStandardCompare:right[@"name"]];
    }];
    self.displayCurrentContainerID = configuredDefaultID ?: systemDefaultID ?: actuallyActiveID;
    self.containers = rows;
    [self.selectedContainerIDs intersectSet:[NSSet setWithArray:[rows valueForKey:@"id"]]];
    [self.tableView reloadData];
}

static NSString * const BDSLaunchConfigPath = @"/var/mobile/Library/Preferences/com.codex.bdspoofer.launch.plist";

static NSDictionary *BDSLaunchConfig(void) {
    NSDictionary *saved = [NSDictionary dictionaryWithContentsOfFile:BDSLaunchConfigPath];
    NSMutableDictionary *config = [@{
        @"enabled": @NO,
        @"rangeText": @"09:00-12:00",
        @"startHour": @9,
        @"startMinute": @0,
        @"endHour": @12,
        @"endMinute": @0,
        @"closeEnabled": @NO,
        @"closeMinMinutes": @120,
        @"closeMaxMinutes": @180,
    } mutableCopy];
    if ([saved isKindOfClass:NSDictionary.class]) [config addEntriesFromDictionary:saved];
    return config;
}

static NSCalendar *BDSLaunchCalendar(void) {
    NSCalendar *calendar = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    calendar.timeZone = NSTimeZone.systemTimeZone;
    return calendar;
}

static NSString *BDSLaunchDayKey(NSDate *date) {
    NSDateComponents *parts = [BDSLaunchCalendar() components:NSCalendarUnitYear|NSCalendarUnitMonth|NSCalendarUnitDay fromDate:date];
    return [NSString stringWithFormat:@"%04ld-%02ld-%02ld", (long)parts.year, (long)parts.month, (long)parts.day];
}

static BOOL BDSParseLaunchRange(NSString *text, NSInteger *startOut, NSInteger *endOut) {
    NSRegularExpression *pattern = [NSRegularExpression regularExpressionWithPattern:@"(\\d{1,2})\\s*[:：]\\s*(\\d{1,2}).*?(\\d{1,2})\\s*[:：]\\s*(\\d{1,2})" options:0 error:nil];
    NSTextCheckingResult *match = [pattern firstMatchInString:text ?: @"" options:0 range:NSMakeRange(0, text.length)];
    if (!match || match.numberOfRanges < 5) return NO;
    NSInteger startHour = [text substringWithRange:[match rangeAtIndex:1]].integerValue;
    NSInteger startMinute = [text substringWithRange:[match rangeAtIndex:2]].integerValue;
    NSInteger endHour = [text substringWithRange:[match rangeAtIndex:3]].integerValue;
    NSInteger endMinute = [text substringWithRange:[match rangeAtIndex:4]].integerValue;
    if (startHour > 23 || endHour > 23 || startMinute > 59 || endMinute > 59) return NO;
    *startOut = startHour * 60 + startMinute;
    *endOut = endHour * 60 + endMinute;
    return YES;
}

static NSDate *BDSDateAtMinute(NSDate *day, NSInteger minute) {
    NSCalendar *calendar = BDSLaunchCalendar();
    NSDateComponents *parts = [calendar components:NSCalendarUnitYear|NSCalendarUnitMonth|NSCalendarUnitDay fromDate:day];
    parts.hour = minute / 60;
    parts.minute = minute % 60;
    parts.second = 0;
    return [calendar dateFromComponents:parts];
}

static NSDate *BDSPickLaunchDate(NSInteger start, NSInteger end, NSDate *now) {
    NSCalendar *calendar = BDSLaunchCalendar();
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

static int BDSSpawnSimple(const char *path, char *const argv[]) {
    pid_t pid = 0;
    int rc = posix_spawn(&pid, path, NULL, NULL, argv, environ);
    if (rc != 0 || pid <= 0) return rc == 0 ? -1 : rc;
    int status = 0;
    if (waitpid(pid, &status, 0) < 0) return -1;
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
}

static int BDSSpawnAsUser(const char *path, char *const argv[], BOOL asMobile) {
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

static BOOL BDSOpenByWorkspace(NSString *bundle, NSString *urlString) {
    dlopen("/System/Library/Frameworks/CoreServices.framework/CoreServices", RTLD_NOW);
    dlopen("/System/Library/Frameworks/MobileCoreServices.framework/MobileCoreServices", RTLD_NOW);
    Class cls = NSClassFromString(@"LSApplicationWorkspace");
    if (!cls || ![cls respondsToSelector:@selector(defaultWorkspace)]) return NO;
    id workspace = [cls performSelector:@selector(defaultWorkspace)];
    if (BDSCallWorkspaceBool(workspace, @selector(openApplicationWithBundleID:), bundle)) return YES;
    NSURL *url = [NSURL URLWithString:urlString];
    return url && BDSCallWorkspaceBool(workspace, @selector(openURL:), url);
}

static BOOL BDSOpenBySpringBoard(NSString *bundle) {
    void *handle = dlopen("/System/Library/PrivateFrameworks/SpringBoardServices.framework/SpringBoardServices", RTLD_NOW);
    if (!handle) return NO;
    int (*launch)(CFStringRef, Boolean) = dlsym(handle, "SBSLaunchApplicationWithIdentifier");
    return launch && launch((__bridge CFStringRef)bundle, false) == 0;
}

static BOOL BDSOpenByFrontApp(void) {
    if ([NSThread isMainThread]) return NO;
    __block BOOL opened = NO;
    dispatch_semaphore_t gate = dispatch_semaphore_create(0);
    dispatch_async(dispatch_get_main_queue(), ^{
        [[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"baiduboxlite://"]
                                           options:@{}
                                 completionHandler:^(BOOL success) {
            opened = success;
            dispatch_semaphore_signal(gate);
        }];
    });
    if (dispatch_semaphore_wait(gate, dispatch_time(DISPATCH_TIME_NOW, 6 * NSEC_PER_SEC)) != 0) return NO;
    return opened;
}

static BOOL BDSPlanIsDue(NSDictionary *config, NSString **tokenOut) {
    if (![config[@"enabled"] boolValue]) return NO;
    NSString *plannedDay = [config[@"plannedDay"] isKindOfClass:NSString.class] ? config[@"plannedDay"] : @"";
    if (![plannedDay isEqualToString:BDSLaunchDayKey(NSDate.date)]) return NO;
    if (![config[@"plannedHour"] respondsToSelector:@selector(integerValue)]) return NO;
    if (![config[@"plannedMinute"] respondsToSelector:@selector(integerValue)]) return NO;
    NSInteger hour = [config[@"plannedHour"] integerValue];
    NSInteger minute = [config[@"plannedMinute"] integerValue];
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return NO;
    NSString *token = [config[@"plannedText"] isKindOfClass:NSString.class] ? config[@"plannedText"] : @"";
    if (!token.length) return NO;
    NSDateComponents *nowParts = [BDSLaunchCalendar() components:NSCalendarUnitHour|NSCalendarUnitMinute fromDate:NSDate.date];
    if (nowParts.hour * 60 + nowParts.minute < hour * 60 + minute) return NO;
    if (tokenOut) *tokenOut = token;
    return YES;
}

static int BDSClaimLock(void) {
    int fd = open("/var/mobile/Library/Preferences/com.codex.bdspoofer.launch.claim", O_CREAT | O_RDWR, 0666);
    if (fd < 0) return -1;
    if (flock(fd, LOCK_EX) != 0) { close(fd); return -1; }
    return fd;
}

static BOOL BDSLaunchBaidu(NSString **errorOut) {
    const char *url = "baiduboxlite://";
    const char *bundle = "com.baidu.BaiduMobileInfo";
    const char *tools[] = {"/var/jb/usr/bin/uiopen", "/usr/bin/uiopen", NULL};
    int lastStatus = -1;
    BOOL foundTool = NO;
    for (int i = 0; tools[i]; i++) {
        if (access(tools[i], X_OK) != 0) continue;
        foundTool = YES;
        char *urlArgs[] = {(char *)tools[i], (char *)url, NULL};
        lastStatus = BDSSpawnAsUser(tools[i], urlArgs, YES);
        if (lastStatus == 0) return YES;
    }
    const char *launchers[] = {"/var/jb/usr/bin/launchctl", "/var/jb/bin/launchctl", "/sbin/launchctl", "/bin/launchctl", NULL};
    for (int i = 0; launchers[i] && foundTool; i++) {
        if (access(launchers[i], X_OK) != 0) continue;
        const char *uiopen = access("/var/jb/usr/bin/uiopen", X_OK) == 0 ? "/var/jb/usr/bin/uiopen" : "/usr/bin/uiopen";
        char *args[] = {(char *)launchers[i], "asuser", "501", (char *)uiopen, (char *)url, NULL};
        lastStatus = BDSSpawnAsUser(launchers[i], args, NO);
        if (lastStatus == 0) return YES;
    }
    if (BDSOpenByFrontApp()) return YES;
    if (BDSOpenByWorkspace(@(bundle), @(url))) return YES;
    if (BDSOpenBySpringBoard(@(bundle))) return YES;
    if (errorOut) {
        *errorOut = foundTool
            ? [NSString stringWithFormat:@"没打开，退出码 %d", lastStatus]
            : @"没打开，手机上没有 uiopen";
    }
    return NO;
}

static void BDSAddJailbreakRoot(NSMutableOrderedSet<NSString *> *roots, NSString *appPath) {
    if (!appPath.length) return;
    NSRange marker = [appPath rangeOfString:@"/Applications/" options:NSBackwardsSearch];
    if (marker.location == NSNotFound) return;
    NSString *root = [appPath substringToIndex:marker.location];
    if (root.length) [roots addObject:root];
}

static NSArray<NSString *> *BDSJailbreakRoots(void) {
    NSMutableOrderedSet<NSString *> *roots = [NSMutableOrderedSet orderedSet];
    NSString *bundlePath = NSBundle.mainBundle.bundlePath;
    BDSAddJailbreakRoot(roots, bundlePath);
    char resolved[PATH_MAX] = {0};
    if (bundlePath.length && realpath(bundlePath.fileSystemRepresentation, resolved)) {
        BDSAddJailbreakRoot(roots, [NSString stringWithUTF8String:resolved]);
    }
    [roots addObject:@"/var/jb"];
    [roots addObject:@""];
    return roots.array;
}

static NSString *BDSFirstExecutable(NSArray<NSString *> *paths) {
    for (NSString *path in paths) {
        if (path.length && access(path.fileSystemRepresentation, X_OK) == 0) return path;
    }
    return nil;
}

static void BDSWriteLaunchJob(NSString *plistPath, NSString *bin) {
    NSDictionary *job = @{
        @"Label": @"com.codex.bdspoofer.launch",
        @"ProgramArguments": @[bin],
        @"RunAtLoad": @YES,
        @"KeepAlive": @YES,
        @"ThrottleInterval": @10,
    };
    [job writeToFile:plistPath atomically:YES];
}

static int BDSSpawnCaptured(const char *path, char *const argv[], BOOL asRoot, NSString **output);

static void BDSEnsureLaunchDaemon(void) {
    NSMutableArray<NSString *> *bins = [NSMutableArray array];
    NSMutableArray<NSString *> *launchers = [NSMutableArray array];
    NSMutableArray<NSString *> *plists = [NSMutableArray array];
    for (NSString *root in BDSJailbreakRoots()) {
        NSString *prefix = root.length ? [root stringByAppendingString:@"/"] : @"/";
        [bins addObject:[prefix stringByAppendingString:@"usr/libexec/BDSLaunchDaemon"]];
        [launchers addObject:[prefix stringByAppendingString:@"usr/bin/launchctl"]];
        [launchers addObject:[prefix stringByAppendingString:@"bin/launchctl"]];
        [plists addObject:[prefix stringByAppendingString:@"Library/LaunchDaemons/com.codex.bdspoofer.launch.plist"]];
    }
    NSString *bin = BDSFirstExecutable(bins);
    if (!bin) {
        BDSWriteLaunchState(@{@"startDetail": [NSString stringWithFormat:@"没有找到后台程序\n%@", NSBundle.mainBundle.bundlePath ?: @""]});
        return;
    }
    NSString *job = @"/var/mobile/Library/Preferences/com.codex.bdspoofer.launch.job.plist";
    NSString *agent = @"/var/mobile/Library/LaunchAgents/com.codex.bdspoofer.launch.plist";
    [[NSFileManager defaultManager] createDirectoryAtPath:agent.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
    BDSWriteLaunchJob(job, bin);
    BDSWriteLaunchJob(agent, bin);
    chmod(job.fileSystemRepresentation, 0644);
    chmod(agent.fileSystemRepresentation, 0644);
    for (NSString *plist in plists) {
        if (access(plist.fileSystemRepresentation, W_OK) == 0) BDSWriteLaunchJob(plist, bin);
    }
    NSString *launcher = BDSFirstExecutable(launchers);
    if (!launcher) {
        BDSWriteLaunchState(@{@"startDetail": [NSString stringWithFormat:@"没有找到 launchctl\n%@", bin]});
        return;
    }
    const char *launch = launcher.fileSystemRepresentation;
    const char *jobPath = job.fileSystemRepresentation;
    NSString *note = nil;
    char *drop[] = {(char *)launch, "bootout", "system/com.codex.bdspoofer.launch", NULL};
    BDSSpawnCaptured(launch, drop, YES, &note);
    char *enable[] = {(char *)launch, "enable", "system/com.codex.bdspoofer.launch", NULL};
    BDSSpawnCaptured(launch, enable, YES, &note);
    char *bootJob[] = {(char *)launch, "bootstrap", "system", (char *)jobPath, NULL};
    int started = BDSSpawnCaptured(launch, bootJob, YES, &note);
    char *kick[] = {(char *)launch, "kickstart", "-k", "system/com.codex.bdspoofer.launch", NULL};
    int kicked = BDSSpawnCaptured(launch, kick, YES, &note);
    if (kicked == 0) started = 0;
    if (started != 0) {
        NSString *reason = note.length ? note : [NSString stringWithFormat:@"launchctl %d", started];
        BDSWriteLaunchState(@{@"startDetail": [NSString stringWithFormat:@"系统后台没接上\n%@", reason]});
        return;
    }
    BDSWriteLaunchState(@{@"startDetail": @"已交给系统后台"});
}

static int BDSSpawnCaptured(const char *path, char *const argv[], BOOL asRoot, NSString **output) {
    int pipefd[2] = {-1, -1};
    if (pipe(pipefd) != 0) return -1;
    posix_spawn_file_actions_t actions;
    posix_spawn_file_actions_init(&actions);
    posix_spawn_file_actions_adddup2(&actions, pipefd[1], STDOUT_FILENO);
    posix_spawn_file_actions_adddup2(&actions, pipefd[1], STDERR_FILENO);
    posix_spawn_file_actions_addclose(&actions, pipefd[0]);
    posix_spawnattr_t attr;
    posix_spawnattr_init(&attr);
    if (asRoot) {
        int (*setPersona)(void *, uid_t, uint32_t) = (int (*)(void *, uid_t, uint32_t))dlsym(RTLD_DEFAULT, "posix_spawnattr_set_persona_np");
        int (*setUid)(void *, uid_t) = (int (*)(void *, uid_t))dlsym(RTLD_DEFAULT, "posix_spawnattr_set_persona_uid_np");
        int (*setGid)(void *, uid_t) = (int (*)(void *, uid_t))dlsym(RTLD_DEFAULT, "posix_spawnattr_set_persona_gid_np");
        BOOL personaReady = setPersona && setUid && setGid &&
            setPersona(&attr, 99, 1) == 0 && setUid(&attr, 0) == 0 && setGid(&attr, 0) == 0;
        if (!personaReady) {
            posix_spawnattr_destroy(&attr);
            posix_spawnattr_init(&attr);
        }
    }
    pid_t pid = 0;
    int rc = posix_spawn(&pid, path, &actions, &attr, argv, environ);
    posix_spawn_file_actions_destroy(&actions);
    posix_spawnattr_destroy(&attr);
    close(pipefd[1]);
    NSMutableData *data = [NSMutableData data];
    char buf[256];
    ssize_t count = 0;
    while ((count = read(pipefd[0], buf, sizeof(buf))) > 0) [data appendBytes:buf length:(NSUInteger)count];
    close(pipefd[0]);
    int status = 0;
    if (rc == 0 && waitpid(pid, &status, 0) < 0) rc = -1;
    NSString *text = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] ?: @"";
    text = [[text stringByReplacingOccurrencesOfString:@"\n" withString:@" "] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (text.length > 160) text = [text substringToIndex:160];
    if (output && text.length) *output = text;
    if (rc != 0) return rc;
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
}

static void BDSLaunchTick(void) {
    BDSWriteLaunchState(@{@"heartbeat": NSDate.date});
    NSDictionary *config = [NSDictionary dictionaryWithContentsOfFile:BDSLaunchConfigPath];
    NSString *token = nil;
    if (!BDSPlanIsDue(config, &token)) return;
    int claim = BDSClaimLock();
    NSDictionary *state = [NSDictionary dictionaryWithContentsOfFile:BDSLaunchStatePath];
    if ([state[@"lastWindow"] isEqualToString:token] || [state[@"wakeTried"] isEqualToString:token]) {
        if (claim >= 0) close(claim);
        return;
    }
    NSDate *daemonBeat = [state[@"daemonHeartbeat"] isKindOfClass:NSDate.class] ? state[@"daemonHeartbeat"] : nil;
    if (daemonBeat && [NSDate.date timeIntervalSinceDate:daemonBeat] < 30) {
        if (claim >= 0) close(claim);
        return;
    }
    NSString *error = nil;
    if (BDSLaunchBaidu(&error)) {
        NSDate *openedAt = NSDate.date;
        BDSUpdateLaunchState(^(NSMutableDictionary *latest) {
            BDSAppendLaunch(latest, token, openedAt);
        });
    } else if (error.length) {
        BDSWriteLaunchState(@{@"lastError": error, @"lastAttempt": NSDate.date});
    }
    if (claim >= 0) close(claim);
}

static void BDSStartLaunchTicker(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        BDSEnsureLaunchDaemon();
        dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
        dispatch_source_set_timer(timer, DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC, 1 * NSEC_PER_SEC);
        dispatch_source_set_event_handler(timer, ^{ BDSLaunchTick(); });
        dispatch_resume(timer);
        static dispatch_source_t heldTimer;
        heldTimer = timer;
    });
}

static BOOL BDSWakeModuleLoaded(NSDictionary *state, NSString **versionOut) {
    if (![state[@"wakeModuleReady"] boolValue]) return NO;
    NSString *ver = [state[@"wakeModuleVersion"] isKindOfClass:NSString.class] ? state[@"wakeModuleVersion"] : @"";
    if (versionOut) *versionOut = ver;
    return YES;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    // 0: Crane 容器列表；1: 定时启动；2: 橙色总一键随机；3: 六级配置；4: 填写应用版本
    return 5;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) {
        return [NSString stringWithFormat:@"选择目标容器（已选 %lu / %lu）",
                (unsigned long)self.selectedContainerIDs.count,
                (unsigned long)self.containers.count];
    }
    if (section == 1) return @"定时启动";
    if (section == 3) {
        return self.selectedContainerIDs.count
            ? @"六级配置（按选中容器状态汇总）"
            : @"六级配置（请先勾选上方容器）";
    }
    if (section == 4) return @"应用版本";
    return nil;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return self.containers.count ? (NSInteger)self.containers.count : 1;
    if (section == 1 || section == 2 || section == 4) return 1;
    return (NSInteger)BDSTierDefinitions().count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    if (section == 0) return 26.0;
    if (section == 2) return 8.0;
    return 24.0;
}

- (CGFloat)tableView:(UITableView *)tableView heightForFooterInSection:(NSInteger)section {
    return 0.01;
}

- (UIView *)tableView:(UITableView *)tableView viewForFooterInSection:(NSInteger)section {
    return [[UIView alloc] initWithFrame:CGRectZero];
}

- (NSAttributedString *)launchScheduleAttributedSummary {
    NSDictionary *config = BDSLaunchConfig();
    UIFont *subFont = [UIFont systemFontOfSize:13];
    if (![config[@"enabled"] boolValue]) {
        return [[NSAttributedString alloc] initWithString:@"已关闭"
                                               attributes:@{
            NSFontAttributeName: subFont,
            NSForegroundColorAttributeName: UIColor.secondaryLabelColor,
        }];
    }
    NSString *rangeText = [config[@"rangeText"] isKindOfClass:NSString.class] && [config[@"rangeText"] length] ? config[@"rangeText"] : @"09:00-12:00";
    NSString *line1 = [NSString stringWithFormat:@"每天 %@ 之间随机打开", rangeText];
    NSMutableAttributedString *attr = [[NSMutableAttributedString alloc] initWithString:line1 attributes:@{
        NSFontAttributeName: subFont,
        NSForegroundColorAttributeName: UIColor.secondaryLabelColor,
    }];
    NSString *planned = [config[@"plannedText"] isKindOfClass:NSString.class] ? config[@"plannedText"] : @"";
    if (planned.length) {
        NSAttributedString *line2 = [[NSAttributedString alloc] initWithString:[@"\n本次 " stringByAppendingString:planned]
                                                                    attributes:@{
            NSFontAttributeName: [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightMedium],
            NSForegroundColorAttributeName: UIColor.systemRedColor,
        }];
        [attr appendAttributedString:line2];
    }
    return attr;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        if (!self.containers.count) {
            UITableViewCell *empty = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
            empty.textLabel.text = @"暂无可用容器（点右上角刷新）";
            empty.textLabel.textColor = UIColor.secondaryLabelColor;
            empty.textLabel.font = [UIFont systemFontOfSize:14];
            empty.selectionStyle = UITableViewCellSelectionStyleNone;
            return empty;
        }
        static NSString *identifier = @"ContainerCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];
        NSDictionary *row = self.containers[(NSUInteger)indexPath.row];
        NSString *containerID = row[@"id"];
        BOOL selected = [self.selectedContainerIDs containsObject:containerID];
        BOOL active = [containerID isEqualToString:self.displayCurrentContainerID];
        NSString *currentSuffix = @"（当前）";
        NSString *title = active ? [NSString stringWithFormat:@"%@%@", row[@"name"], currentSuffix] : row[@"name"];
        NSMutableAttributedString *styledTitle = [[NSMutableAttributedString alloc] initWithString:title];
        if (active) {
            [styledTitle addAttribute:NSForegroundColorAttributeName
                               value:UIColor.systemRedColor
                               range:NSMakeRange(title.length-currentSuffix.length, currentSuffix.length)];
        }
        cell.textLabel.attributedText = styledTitle;
        cell.detailTextLabel.text = row[@"summary"];
        cell.detailTextLabel.numberOfLines = 3;
        cell.accessoryType = selected ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        return cell;
    }

    if (indexPath.section == 1) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
        cell.textLabel.text = @"定时启动极速";
        cell.detailTextLabel.attributedText = [self launchScheduleAttributedSummary];
        cell.detailTextLabel.numberOfLines = 2;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }

    if (indexPath.section == 2) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        BOOL hasSelection = self.selectedContainerIDs.count > 0;
        cell.backgroundColor = hasSelection ? BDSOrangeTotalColor() : [BDSOrangeTotalColor() colorWithAlphaComponent:0.55];
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        UILabel *label = [[UILabel alloc] init];
        label.translatesAutoresizingMaskIntoConstraints = NO;
        label.text = hasSelection
            ? [NSString stringWithFormat:@"总一键随机（写入 %lu 个容器）", (unsigned long)self.selectedContainerIDs.count]
            : @"总一键随机（先勾选上方容器）";
        label.font = [UIFont boldSystemFontOfSize:17];
        label.textColor = UIColor.whiteColor;
        label.textAlignment = NSTextAlignmentCenter;
        [cell.contentView addSubview:label];
        [NSLayoutConstraint activateConstraints:@[
            [label.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:12],
            [label.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-12],
            [label.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:13],
            [label.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-13],
        ]];
        return cell;
    }

    if (indexPath.section == 4) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
        cell.textLabel.text = @"填写应用版本";
        cell.detailTextLabel.text = [self selectedAppVersionText];
        cell.detailTextLabel.numberOfLines = 2;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }

    NSDictionary *tier = BDSTierDefinitions()[(NSUInteger)indexPath.row];
    NSDictionary *config = self.selectedContainerIDs.count ? [self selectedSwitchConfiguration] : nil;
    return BDSBuildTierEntryCell(tier, config);
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        if (!self.containers.count) return;
        NSString *containerID = self.containers[(NSUInteger)indexPath.row][@"id"];
        if ([self.selectedContainerIDs containsObject:containerID]) [self.selectedContainerIDs removeObject:containerID];
        else [self.selectedContainerIDs addObject:containerID];
        [tableView reloadData];
        return;
    }
    if (indexPath.section == 1) {
        [self showLaunchSchedule];
        return;
    }
    if (indexPath.section == 2) {
        [self randomizeAllForSelectedContainers];
        return;
    }
    if (indexPath.section == 4) {
        [self editAppVersionForSelectedContainers];
        return;
    }
    NSDictionary *tier = BDSTierDefinitions()[(NSUInteger)indexPath.row];
    [self showTierDetail:tier];
}

- (void)showTierDetail:(NSDictionary *)tier {
    if (!self.selectedContainerIDs.count) {
        [self showMessage:@"尚未选择容器" detail:@"请先勾选上方至少一个 Crane 容器，再进入对应分级设置。"];
        return;
    }
    BDSTierDetailPage *page = [[BDSTierDetailPage alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.tier = tier;
    page.configuration = [self selectedSwitchConfiguration];
    __weak BDSManagerViewController *weakSelf = self;
    page.configurationProvider = ^NSDictionary *{
        return [weakSelf selectedSwitchConfiguration];
    };
    page.saveChanges = ^BOOL(NSDictionary *changes) {
        NSMutableDictionary *merged = [changes mutableCopy] ?: [NSMutableDictionary dictionary];
        if (changes[@"cuidIsolation"]) merged[@"cuidOff112404"] = @YES;
        if (changes[@"blockStatCashTelemetry"]) merged[@"cashBlockDefault192"] = @YES;
        return [weakSelf saveSwitchChanges:merged];
    };

    NSString *tierID = tier[@"id"];
    NSMutableArray<NSDictionary *> *extras = [NSMutableArray array];
    if ([tierID isEqualToString:@"basic"]) {
        [extras addObject:@{
            @"title": @"单独随机基础参数（不动身份和定向）",
            @"subtitle": @"只更换机型、系统版本、主机名、Wi-Fi、存储与电池种子",
            @"action": ^{ [weakSelf randomizeBasicForSelectedContainers]; },
        }];
    } else if ([tierID isEqualToString:@"king"]) {
        [extras addObject:@{
            @"title": @"单独随机高级身份（IDFA / IDFV / CUID / UTDID）",
            @"subtitle": @"只更换五项长期身份，不动基础与定向参数",
            @"action": ^{ [weakSelf randomizeAdvancedForSelectedContainers]; },
        }];
        [extras addObject:@{
            @"title": @"定向指纹细项与单选随机（不锁死）",
            @"subtitle": @"手动勾选系统/机型/屏幕/网页系统/推送 5 项，按需开关或随机",
            @"action": ^{ [weakSelf randomizeTargetedForSelectedContainers]; },
        }];
    } else if ([tierID isEqualToString:@"god"]) {
        [extras addObject:@{
            @"title": @"进入设备标识(CUID) 五子项页",
            @"subtitle": @"总开关 + 设备号 / 新号 / 旧号 / 推号 / 搜号 逐项控制",
            @"action": ^{ [weakSelf showCuidSettings]; },
        }];
        [extras addObject:@{
            @"title": @"清除推送编号（BNPush）",
            @"subtitle": @"清除选中容器共享组中的 BNPush 推送缓存",
            @"color": UIColor.systemOrangeColor,
            @"action": ^{ [weakSelf clearPushIdentityForSelectedContainers]; },
        }];
    }
    page.extraActions = extras;
    [self.navigationController pushViewController:page animated:YES];
}

- (void)randomizeAllForSelectedContainers {
    [self applySelectedContainersWithMode:BDSRandomModeAll];
}

- (void)randomizeBasicForSelectedContainers {
    [self applySelectedContainersWithMode:BDSRandomModeBasic];
}

- (void)randomizeAdvancedForSelectedContainers {
    [self applySelectedContainersWithMode:BDSRandomModeAdvanced];
}

- (void)randomizeTargetedForSelectedContainers {
    if(!self.selectedContainerIDs.count) { [self showMessage:@"尚未选择容器" detail:@"请先选择需要配置的容器。"]; return; }
    BDSTargetedPage *page=[[BDSTargetedPage alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.selection=[self.targetedSelectionKeys mutableCopy];
    __weak BDSManagerViewController *weakSelf=self;
    page.selectionChanged=^BOOL(NSSet *selected) { weakSelf.targetedSelectionKeys=[selected mutableCopy]; return YES; };
    page.randomize=^{
        [weakSelf.navigationController popViewControllerAnimated:NO];
        [weakSelf applySelectedContainersWithMode:BDSRandomModeTargeted];
    };
    [self.navigationController pushViewController:page animated:YES];
}

- (NSDictionary *)selectedSwitchConfiguration {
    NSMutableDictionary *combined=nil;
    for(NSDictionary *row in self.containers) {
        if(![self.selectedContainerIDs containsObject:row[@"id"]]) continue;
        NSDictionary *config=[NSDictionary dictionaryWithContentsOfFile:row[@"path"]];
        if(!combined) combined=[config mutableCopy];
        else for(NSString *key in BDSSafeSwitchValues()) combined[key]=@([combined[key] boolValue] && [config[key] boolValue]);
    }
    // 拦截启动时间上报是纯拦截开关，不随一键随机走：
    // 容器 plist 没写过这个键就默认开；用户手动关过（显式存 @NO）保持关。
    if (combined && !combined[@"blockLaunchTimeUpload"]) combined[@"blockLaunchTimeUpload"] = @YES;
    return combined ?: @{};
}

- (NSString *)selectedAppVersionText {
    if (!self.selectedContainerIDs.count) return @"先勾选上方容器，再点这一项";
    NSString *found = nil;
    BOOL mixed = NO;
    for (NSDictionary *row in self.containers) {
        if (![self.selectedContainerIDs containsObject:row[@"id"]]) continue;
        NSDictionary *config = [NSDictionary dictionaryWithContentsOfFile:row[@"path"]];
        NSString *version = [config[@"appVersion"] isKindOfClass:NSString.class] ? config[@"appVersion"] : @"";
        if (!found) found = version;
        else if (![found isEqualToString:version]) mixed = YES;
    }
    if (mixed) return @"选中的容器填的号不一样";
    return found.length ? found : @"还没填，用安装包原来的号";
}

- (void)editAppVersionForSelectedContainers {
    if (!self.selectedContainerIDs.count) {
        [self showMessage:@"尚未选择容器" detail:@"请先勾选上方容器，再填应用版本。"];
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"填写应用版本"
                                                                   message:@"只改这一项。应用来问安装包版本时用你填的号，例如 7.30.0。留空就用安装包原来的号。保存后把应用彻底关掉再打开。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    NSString *current = [self selectedAppVersionText];
    BOOL hasOneValue = self.selectedContainerIDs.count > 0 && [current rangeOfString:@"."].location != NSNotFound;
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"例如 7.30.0，留空用原来的号";
        field.text = hasOneValue ? current : @"";
        field.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak BDSManagerViewController *weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        NSString *version = [alert.textFields[0].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        NSRange match = version.length ? [version rangeOfString:@"^[0-9]+(\\.[0-9]+){1,3}$" options:NSRegularExpressionSearch] : NSMakeRange(0, 0);
        if (version.length && (match.location == NSNotFound || match.length != version.length)) {
            [weakSelf showMessage:@"格式不对" detail:@"请输入例如 7.30.0，或留空恢复安装包原来的号。"];
            return;
        }
        BOOL saved = [weakSelf saveSwitchChanges:@{@"appVersion": version ?: @""}];
        [weakSelf showMessage:saved ? @"已写入" : @"没写上" detail:saved ? @"只改了应用版本。把应用彻底关掉再打开，然后再看它读到的号。" : @"请刷新容器列表后再试。"];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (BOOL)saveSwitchChanges:(NSDictionary *)changes {
    if(!self.selectedContainerIDs.count) return NO;
    BOOL saved=YES;
    for(NSDictionary *row in self.containers) {
        if(![self.selectedContainerIDs containsObject:row[@"id"]]) continue;
        NSString *path=row[@"path"];
        NSDictionary *existing=[NSDictionary dictionaryWithContentsOfFile:path];
        if(!existing) { saved=NO; continue; }
        NSMutableDictionary *config=[existing mutableCopy];
        [config addEntriesFromDictionary:changes];
        if(!BDSWriteContainerConfig(path,config)) saved=NO;
    }
    [self reloadContainers];
    return saved;
}

- (void)showAssociationSettings {
    if(!self.selectedContainerIDs.count) { [self showMessage:@"尚未选择容器" detail:@"请先选择需要配置的容器。"]; return; }
    BDSAssociationPage *page=[[BDSAssociationPage alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.configuration=[self selectedSwitchConfiguration];
    __weak BDSManagerViewController *weakSelf=self;
    page.saveChanges=^BOOL(NSDictionary *changes) {
        NSMutableDictionary *merged = [changes mutableCopy] ?: [NSMutableDictionary dictionary];
        if (changes[@"cuidIsolation"]) merged[@"cuidOff112404"] = @YES;
        if (changes[@"blockStatCashTelemetry"]) merged[@"cashBlockDefault192"] = @YES;
        return [weakSelf saveSwitchChanges:merged];
    };
    [self.navigationController pushViewController:page animated:YES];
}

- (void)showCuidSettings {
    if(!self.selectedContainerIDs.count) { [self showMessage:@"尚未选择容器" detail:@"请先选择需要配置的容器。"]; return; }
    BDSCuidPage *page=[[BDSCuidPage alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.configuration=[self selectedSwitchConfiguration];
    __weak BDSManagerViewController *weakSelf=self;
    page.saveChanges=^BOOL(NSDictionary *changes) {
        NSMutableDictionary *merged = [changes mutableCopy] ?: [NSMutableDictionary dictionary];
        merged[@"cuidOff112404"] = @YES;
        return [weakSelf saveSwitchChanges:merged];
    };
    [self.navigationController pushViewController:page animated:YES];
}

- (void)restoreSafeSettings {
    if(!self.selectedContainerIDs.count) { [self showMessage:@"尚未选择容器" detail:@"请先选择需要恢复安全设置的容器。"]; return; }
    BOOL saved=[self saveSwitchChanges:BDSSafeSwitchValues()];
    [self showMessage:saved?@"已恢复安全":@"部分保存失败" detail:saved?@"选中容器的所有开关已关闭，参数值保留。请彻底关闭百度后重新打开。":@"请刷新容器列表后检查设置。"];
}

#pragma mark - 五、配置落盘校验与推送编号清理

- (NSArray<NSString *> *)pushPreferencePathsForContainerID:(NSString *)containerID {
    if (!containerID.length || !self.crane) return @[];
    NSMutableArray<NSString *> *roots = [NSMutableArray array];
    if ([self.crane respondsToSelector:@selector(enumerate:pathsAssociatedToContainerWithIdentifier:ofApplicationWithIdentifier:)]) {
        [self.crane enumerate:^(BDSCraneContainerPathType type, NSString *identifier, NSString *path) {
            (void)identifier;
            if (type == BDSCraneContainerPathTypeGroup && path.length) [roots addObject:path];
        } pathsAssociatedToContainerWithIdentifier:containerID ofApplicationWithIdentifier:BDSBaiduBundleID];
    }
    NSString *plistName = @"group.com.baidu.BaiduMobileInfo.plist";
    NSMutableOrderedSet<NSString *> *paths = [NSMutableOrderedSet orderedSet];
    for (NSString *root in roots) {
        [paths addObject:[[root stringByAppendingPathComponent:@"Library/Preferences"] stringByAppendingPathComponent:plistName]];
        if ([containerID.uppercaseString isEqualToString:@"DEFAULT"]) continue;
        NSString *craneCopy = [root stringByAppendingPathComponent:@"Library"];
        craneCopy = [craneCopy stringByAppendingPathComponent:@"___Crane_Containers"];
        craneCopy = [craneCopy stringByAppendingPathComponent:containerID];
        craneCopy = [craneCopy stringByAppendingPathComponent:@"Library/Preferences"];
        [paths addObject:[craneCopy stringByAppendingPathComponent:plistName]];
    }
    return paths.array;
}

- (void)clearPushIdentityForSelectedContainers {
    if (!self.selectedContainerIDs.count) {
        [self showMessage:@"尚未选择容器" detail:@"请先点选要清除推送编号的容器。"];
        return;
    }
    NSArray<NSString *> *keys = @[@"BNPush_cuid", @"BNPush_cacheCuid", @"BNPush_token", @"BNPush_channelid", @"BNPush_status"];
    NSMutableArray<NSString *> *lines = [NSMutableArray array];
    for (NSDictionary *row in self.containers) {
        NSString *containerID = row[@"id"];
        if (![self.selectedContainerIDs containsObject:containerID]) continue;
        NSArray<NSString *> *paths = [self pushPreferencePathsForContainerID:containerID];
        NSUInteger removed = 0;
        BOOL foundFile = NO;
        for (NSString *path in paths) {
            NSMutableDictionary *prefs = [[NSDictionary dictionaryWithContentsOfFile:path] mutableCopy];
            if (!prefs) continue;
            foundFile = YES;
            for (NSString *key in keys) {
                if (prefs[key]) { [prefs removeObjectForKey:key]; removed++; }
            }
            [prefs writeToFile:path atomically:YES];
        }
        if (!foundFile) [lines addObject:[NSString stringWithFormat:@"%@：还没有推送配置", row[@"name"]]];
        else if (!removed) [lines addObject:[NSString stringWithFormat:@"%@：推送编号本来就是空的", row[@"name"]]];
        else [lines addObject:[NSString stringWithFormat:@"%@：清掉 %lu 项", row[@"name"], (unsigned long)removed]];
    }
    [self showMessage:@"推送编号已处理" detail:[NSString stringWithFormat:@"%@\n\n请彻底关闭百度极速后再打开。", [lines componentsJoinedByString:@"\n"]]];
}

- (void)applySelectedContainersWithMode:(BDSRandomMode)mode {
    if (!self.selectedContainerIDs.count) {
        [self showMessage:@"尚未选择容器" detail:@"请先点击需要配置的 Crane 容器。"];
        return;
    }

    NSMutableArray<NSString *> *successes = [NSMutableArray array];
    NSMutableArray<NSString *> *failures = [NSMutableArray array];
    NSSet<NSString *> *targetedSelection = [self.targetedSelectionKeys copy];
    for (NSDictionary *row in self.containers) {
        NSString *containerID = row[@"id"];
        if (![self.selectedContainerIDs containsObject:containerID]) continue;
        NSString *configPath = row[@"path"];
        if (!configPath.length) configPath = [self configPathForContainerID:containerID];
        if (!configPath.length) {
            [failures addObject:[NSString stringWithFormat:@"%@：没有取得容器路径", row[@"name"]]];
            continue;
        }

        NSString *documents = configPath.stringByDeletingLastPathComponent;
        NSError *directoryError = nil;
        if (![[NSFileManager defaultManager] createDirectoryAtPath:documents
                                       withIntermediateDirectories:YES
                                                        attributes:@{NSFilePosixPermissions:@0755}
                                                             error:&directoryError]) {
            [failures addObject:[NSString stringWithFormat:@"%@：%@", row[@"name"], directoryError.localizedDescription]];
            continue;
        }

        NSDictionary *existing = [NSDictionary dictionaryWithContentsOfFile:configPath];
        NSMutableDictionary *config = BDSCreateRandomConfig(existing, mode, targetedSelection);
        if (!config.count) {
            [failures addObject:[NSString stringWithFormat:@"%@：没有生成有效配置", row[@"name"]]];
            continue;
        }
        config[@"managerContainerIdentifier"] = containerID;
        config = BDSConfigForPersistentStorage(config);
        NSError *serializationError = nil;
        NSData *data = [NSPropertyListSerialization dataWithPropertyList:config
                                                                   format:NSPropertyListXMLFormat_v1_0
                                                                  options:0 error:&serializationError];
        NSError *writeError = nil;
        BOOL wrote = data && [data writeToFile:configPath options:NSDataWritingAtomic error:&writeError];
        if (!wrote) {
            NSError *error = writeError ?: serializationError;
            [failures addObject:[NSString stringWithFormat:@"%@：%@", row[@"name"], error.localizedDescription ?: @"写入失败"]];
            continue;
        }
        [[NSFileManager defaultManager] setAttributes:@{NSFilePosixPermissions:@0644}
                                         ofItemAtPath:configPath error:nil];

        NSDictionary *verified = [NSDictionary dictionaryWithContentsOfFile:configPath];
        BOOL identifierMatches = [verified[@"managerContainerIdentifier"] isEqualToString:containerID];
        BOOL contentMatches = [verified isEqualToDictionary:config];
        if (!identifierMatches || !contentMatches) {
            [failures addObject:[NSString stringWithFormat:@"%@：写后回读校验失败\n%@",
                row[@"name"], configPath]];
            continue;
        }
        if (mode == BDSRandomModeAll) {
            NSString *lockPath = [documents stringByAppendingPathComponent:@"bds_cuid_lock.plist"];
            [[NSFileManager defaultManager] removeItemAtPath:lockPath error:nil];
            [successes addObject:[NSString stringWithFormat:@"%@：%@ / iOS %@\n本地 IP：%@\n设备标识五项已打开",
                row[@"name"], config[@"deviceProfileName"], config[@"systemVersion"], config[@"localIP"]]];
        } else if (mode == BDSRandomModeAdvanced) {
            [successes addObject:[NSString stringWithFormat:@"%@：五项高级身份参数已更换", row[@"name"]]];
        } else {
            if (mode == BDSRandomModeTargeted) {
                NSMutableArray<NSString *> *selectedNames = [NSMutableArray array];
                NSArray<NSString *> *keys = BDSTargetedKeys();
                NSArray<NSString *> *names = BDSTargetedNames();
                for (NSUInteger i = 0; i < keys.count; i++) {
                    if ([targetedSelection containsObject:keys[i]]) [selectedNames addObject:names[i]];
                }
                NSString *resultDetail = BDSTargetedResultDetail(config, targetedSelection);
                [successes addObject:[NSString stringWithFormat:@"%@：已随机 %@%@%@",
                    row[@"name"], [selectedNames componentsJoinedByString:@"、"],
                    resultDetail.length ? @"\n" : @"", resultDetail ?: @""]];
            } else {
                [successes addObject:[NSString stringWithFormat:@"%@：%@ / iOS %@（基础）",
                    row[@"name"], config[@"deviceProfileName"], config[@"systemVersion"]]];
            }
        }
    }

    [self reloadContainers];
    NSMutableString *detail = [NSMutableString string];
    if (successes.count) [detail appendFormat:@"成功：\n%@", [successes componentsJoinedByString:@"\n"]];
    if (failures.count) [detail appendFormat:@"%@失败：\n%@", detail.length ? @"\n\n" : @"", [failures componentsJoinedByString:@"\n"]];
    if (successes.count) {
        if (mode == BDSRandomModeAll) {
            [detail appendString:@"\n\n基础参数、高级身份、本地 IP 已写入，设备标识五项已打开。现在再打开极速。容器必须是还没打开过极速的。"];
        } else if (mode == BDSRandomModeBasic) {
            [detail appendString:@"\n\n仅基础参数已更换；高级身份、定向参数与所有开关保持不变。"];
        } else if (mode == BDSRandomModeAdvanced) {
            [detail appendString:@"\n\n只更换 IDFA、IDFV、DeviceID、CUID、UTDID；其他参数和开关均未改变。"];
        } else {
            [detail appendString:@"\n\n仅已选择的定向参数已更换；基础参数、高级身份及常规开关保持不变。"];
        }
        if (mode != BDSRandomModeAll) {
            [detail appendString:@"\n未运行的容器可直接首次打开；已在后台运行的百度仍需彻底结束一次再打开。"];
        }
    }
    [self showMessage:failures.count ? @"配置完成（部分失败）" : @"配置已写入" detail:detail];
}

- (void)showMessage:(NSString *)title detail:(NSString *)detail {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:detail
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)showLaunchSchedule {
    BDSLaunchSchedulePage *page = [[BDSLaunchSchedulePage alloc] initWithStyle:UITableViewStyleInsetGrouped];
    [self.navigationController pushViewController:page animated:YES];
}

@end

@implementation BDSClockSlotsView {
    NSMutableArray<NSString *> *_digits;
    NSArray<UIButton *> *_buttons;
    UILabel *_statusLabel;
    NSInteger _activeIndex;
    UIToolbar *_accessoryBar;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.translatesAutoresizingMaskIntoConstraints = NO;
    _digits = [@[@"0", @"9", @"0", @"0", @"1", @"2", @"0", @"0"] mutableCopy];
    _activeIndex = 0;

    UIView *row = [[UIView alloc] init];
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:row];

    NSMutableArray<UIButton *> *buttons = [NSMutableArray arrayWithCapacity:8];
    NSMutableArray<UIView *> *items = [NSMutableArray arrayWithCapacity:11];
    NSMutableArray<NSNumber *> *gaps = [NSMutableArray arrayWithCapacity:11];
    for (NSInteger i = 0; i < 8; i++) {
        if (i == 2 || i == 6) {
            UILabel *colon = [[UILabel alloc] init];
            colon.translatesAutoresizingMaskIntoConstraints = NO;
            colon.text = @":";
            colon.textAlignment = NSTextAlignmentCenter;
            colon.font = [UIFont monospacedDigitSystemFontOfSize:20 weight:UIFontWeightSemibold];
            colon.textColor = UIColor.secondaryLabelColor;
            [colon.widthAnchor constraintEqualToConstant:8].active = YES;
            [items addObject:colon];
            [gaps addObject:@3];
        } else if (i == 4) {
            UILabel *dash = [[UILabel alloc] init];
            dash.translatesAutoresizingMaskIntoConstraints = NO;
            dash.text = @"–";
            dash.textAlignment = NSTextAlignmentCenter;
            dash.font = [UIFont monospacedDigitSystemFontOfSize:18 weight:UIFontWeightSemibold];
            dash.textColor = UIColor.secondaryLabelColor;
            [dash.widthAnchor constraintEqualToConstant:14].active = YES;
            [items addObject:dash];
            [gaps addObject:@4];
        }
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.translatesAutoresizingMaskIntoConstraints = NO;
        btn.tag = i;
        btn.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:20 weight:UIFontWeightSemibold];
        btn.layer.cornerRadius = 8;
        btn.layer.borderWidth = 1.5;
        [btn addTarget:self action:@selector(slotTapped:) forControlEvents:UIControlEventTouchUpInside];
        [btn.widthAnchor constraintEqualToConstant:30].active = YES;
        [btn.heightAnchor constraintEqualToConstant:36].active = YES;
        [buttons addObject:btn];
        [items addObject:btn];
        [gaps addObject:(i == 4 ? @4 : @3)];
    }
    _buttons = [buttons copy];

    UIView *prev = nil;
    for (NSUInteger idx = 0; idx < items.count; idx++) {
        UIView *view = items[idx];
        [row addSubview:view];
        [view.centerYAnchor constraintEqualToAnchor:row.centerYAnchor].active = YES;
        if (prev) {
            CGFloat gap = [gaps[idx] doubleValue];
            [view.leadingAnchor constraintEqualToAnchor:prev.trailingAnchor constant:gap].active = YES;
        } else {
            [view.leadingAnchor constraintEqualToAnchor:row.leadingAnchor].active = YES;
        }
        prev = view;
    }
    [prev.trailingAnchor constraintEqualToAnchor:row.trailingAnchor].active = YES;
    [row.heightAnchor constraintEqualToConstant:36].active = YES;

    _statusLabel = [[UILabel alloc] init];
    _statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _statusLabel.font = [UIFont monospacedDigitSystemFontOfSize:11.5 weight:UIFontWeightRegular];
    _statusLabel.textAlignment = NSTextAlignmentCenter;
    [self addSubview:_statusLabel];

    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:self.topAnchor constant:9],
        [row.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [_statusLabel.topAnchor constraintEqualToAnchor:row.bottomAnchor constant:5],
        [_statusLabel.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:12],
        [_statusLabel.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-12],
        [_statusLabel.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-7],
    ]];

    UIToolbar *bar = [[UIToolbar alloc] initWithFrame:CGRectMake(0, 0, 320, 44)];
    UIBarButtonItem *flex = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
    UIBarButtonItem *done = [[UIBarButtonItem alloc] initWithTitle:@"完成" style:UIBarButtonItemStyleDone target:self action:@selector(finishEditing)];
    bar.items = @[flex, done];
    [bar sizeToFit];
    _accessoryBar = bar;

    [self refreshUI];
    return self;
}

- (UIView *)inputAccessoryView {
    return _accessoryBar;
}

- (UIKeyboardType)keyboardType {
    return UIKeyboardTypeNumberPad;
}

- (UITextAutocorrectionType)autocorrectionType {
    return UITextAutocorrectionTypeNo;
}

- (BOOL)canBecomeFirstResponder {
    return YES;
}

- (BOOL)becomeFirstResponder {
    BOOL ok = [super becomeFirstResponder];
    [self refreshUI];
    return ok;
}

- (BOOL)resignFirstResponder {
    BOOL ok = [super resignFirstResponder];
    [self refreshUI];
    return ok;
}

- (void)finishEditing {
    [self resignFirstResponder];
    if (self.onFinishEditing) self.onFinishEditing();
}

- (BOOL)hasText {
    return YES;
}

- (void)setStartHour:(NSInteger)sh startMinute:(NSInteger)sm endHour:(NSInteger)eh endMinute:(NSInteger)em {
    NSString *s = [NSString stringWithFormat:@"%02ld%02ld%02ld%02ld",
                   (long)MIN(MAX(sh, 0), 23), (long)MIN(MAX(sm, 0), 59),
                   (long)MIN(MAX(eh, 0), 23), (long)MIN(MAX(em, 0), 59)];
    for (NSUInteger i = 0; i < 8 && i < s.length; i++) {
        _digits[i] = [s substringWithRange:NSMakeRange(i, 1)];
    }
    [self refreshUI];
}

- (NSString *)formattedRangeString {
    return [NSString stringWithFormat:@"%@%@:%@%@-%@%@:%@%@",
            _digits[0], _digits[1], _digits[2], _digits[3],
            _digits[4], _digits[5], _digits[6], _digits[7]];
}

- (BOOL)isRangeValidWithMessage:(NSString **)messageOut {
    NSInteger sh = [[_digits[0] stringByAppendingString:_digits[1]] integerValue];
    NSInteger sm = [[_digits[2] stringByAppendingString:_digits[3]] integerValue];
    NSInteger eh = [[_digits[4] stringByAppendingString:_digits[5]] integerValue];
    NSInteger em = [[_digits[6] stringByAppendingString:_digits[7]] integerValue];
    if (sh > 23 || eh > 23 || sm > 59 || em > 59) {
        if (messageOut) *messageOut = @"小时需 00–23，分钟需 00–59";
        return NO;
    }
    if (eh * 60 + em < sh * 60 + sm) {
        if (messageOut) *messageOut = @"结束时间要晚于开始时间";
        return NO;
    }
    if (messageOut) {
        *messageOut = [NSString stringWithFormat:@"%@%@:%@%@ 到 %@%@:%@%@",
                       _digits[0], _digits[1], _digits[2], _digits[3],
                       _digits[4], _digits[5], _digits[6], _digits[7]];
    }
    return YES;
}

- (void)slotTapped:(UIButton *)sender {
    _activeIndex = MIN(MAX(sender.tag, 0), 7);
    if (!self.isFirstResponder) [self becomeFirstResponder];
    [self refreshUI];
}

- (void)insertText:(NSString *)text {
    BOOL changed = NO;
    for (NSUInteger i = 0; i < text.length; i++) {
        unichar c = [text characterAtIndex:i];
        if (c < '0' || c > '9') continue;
        _digits[(NSUInteger)_activeIndex] = [NSString stringWithFormat:@"%C", c];
        if (_activeIndex < 7) _activeIndex++;
        changed = YES;
    }
    if (changed) {
        [self refreshUI];
        if (self.onChanged) self.onChanged();
    }
}

- (void)deleteBackward {
    if (_activeIndex > 0) _activeIndex--;
    [self refreshUI];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    [self refreshUI];
}

- (void)refreshUI {
    NSString *msg = nil;
    BOOL valid = [self isRangeValidWithMessage:&msg];
    BOOL editing = self.isFirstResponder;
    for (NSInteger i = 0; i < 8; i++) {
        UIButton *btn = _buttons[(NSUInteger)i];
        [btn setTitle:_digits[(NSUInteger)i] forState:UIControlStateNormal];
        BOOL active = editing && (i == _activeIndex);
        if (active) {
            btn.backgroundColor = [UIColor.systemBlueColor colorWithAlphaComponent:0.14];
            btn.layer.borderColor = (valid ? UIColor.systemBlueColor : UIColor.systemRedColor).CGColor;
            [btn setTitleColor:UIColor.systemBlueColor forState:UIControlStateNormal];
        } else {
            btn.backgroundColor = UIColor.tertiarySystemFillColor;
            btn.layer.borderColor = (valid ? UIColor.separatorColor : UIColor.systemRedColor).CGColor;
            [btn setTitleColor:UIColor.labelColor forState:UIControlStateNormal];
        }
    }
    _statusLabel.text = msg ?: @"";
    _statusLabel.textColor = valid ? UIColor.secondaryLabelColor : UIColor.systemRedColor;
}

@end

@implementation BDSLaunchSchedulePage

- (UITextField *)makeDurationFieldWithValue:(NSInteger)value {
    UITextField *tf = [[UITextField alloc] initWithFrame:CGRectZero];
    tf.translatesAutoresizingMaskIntoConstraints = NO;
    tf.text = [NSString stringWithFormat:@"%ld", (long)value];
    tf.font = [UIFont monospacedDigitSystemFontOfSize:15 weight:UIFontWeightSemibold];
    tf.textColor = UIColor.labelColor;
    tf.textAlignment = NSTextAlignmentCenter;
    tf.keyboardType = UIKeyboardTypeNumberPad;
    tf.backgroundColor = UIColor.tertiarySystemFillColor;
    tf.layer.cornerRadius = 8;
    tf.layer.borderWidth = 1.5;
    tf.layer.borderColor = UIColor.separatorColor.CGColor;
    UIToolbar *bar = [[UIToolbar alloc] initWithFrame:CGRectMake(0, 0, 320, 44)];
    UIBarButtonItem *flex = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
    UIBarButtonItem *done = [[UIBarButtonItem alloc] initWithTitle:@"完成" style:UIBarButtonItemStyleDone target:self action:@selector(finishDurationEditing)];
    bar.items = @[flex, done];
    [bar sizeToFit];
    tf.inputAccessoryView = bar;
    [tf addTarget:self action:@selector(scheduleAutoSave) forControlEvents:UIControlEventEditingChanged];
    [tf addTarget:self action:@selector(durationEditingEnded) forControlEvents:UIControlEventEditingDidEnd];
    [tf.widthAnchor constraintEqualToConstant:58].active = YES;
    [tf.heightAnchor constraintEqualToConstant:30].active = YES;
    return tf;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"定时启动";
    if (@available(iOS 15.0, *)) {
        self.tableView.sectionHeaderTopPadding = 0;
    }
    self.tableView.tableHeaderView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1, 6)];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 46;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;

    self.navigationItem.hidesBackButton = YES;

    // 左上角大号「返回」（51x31pt 与右上角「关闭」同尺寸，左右对称齐平卡片内容边线）
    UIView *backWrap = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 67, 36)];
    backWrap.translatesAutoresizingMaskIntoConstraints = NO;
    [backWrap.widthAnchor constraintEqualToConstant:67].active = YES;
    [backWrap.heightAnchor constraintEqualToConstant:36].active = YES;
    UIButton *backBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    backBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [backBtn setTitle:@"返回" forState:UIControlStateNormal];
    backBtn.titleLabel.font = [UIFont systemFontOfSize:22 weight:UIFontWeightSemibold];
    backBtn.contentHorizontalAlignment = UIControlContentHorizontalAlignmentCenter;
    [backBtn addTarget:self action:@selector(goBackTapped) forControlEvents:UIControlEventTouchUpInside];
    [backWrap addSubview:backBtn];
    [NSLayoutConstraint activateConstraints:@[
        [backBtn.trailingAnchor constraintEqualToAnchor:backWrap.trailingAnchor],
        [backBtn.centerYAnchor constraintEqualToAnchor:backWrap.centerYAnchor],
        [backBtn.widthAnchor constraintEqualToConstant:51],
        [backBtn.heightAnchor constraintEqualToConstant:31],
    ]];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:backWrap];

    // 右上角大号「关闭」（51x31pt 与下方开关同尺寸、同右轨对齐）
    UIView *closeWrap = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 67, 36)];
    closeWrap.translatesAutoresizingMaskIntoConstraints = NO;
    [closeWrap.widthAnchor constraintEqualToConstant:67].active = YES;
    [closeWrap.heightAnchor constraintEqualToConstant:36].active = YES;
    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    closeBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [closeBtn setTitle:@"关闭" forState:UIControlStateNormal];
    closeBtn.titleLabel.font = [UIFont systemFontOfSize:22 weight:UIFontWeightSemibold];
    closeBtn.contentHorizontalAlignment = UIControlContentHorizontalAlignmentCenter;
    [closeBtn addTarget:self action:@selector(closeManagerApp) forControlEvents:UIControlEventTouchUpInside];
    [closeWrap addSubview:closeBtn];
    [NSLayoutConstraint activateConstraints:@[
        [closeBtn.leadingAnchor constraintEqualToAnchor:closeWrap.leadingAnchor],
        [closeBtn.centerYAnchor constraintEqualToAnchor:closeWrap.centerYAnchor],
        [closeBtn.widthAnchor constraintEqualToConstant:51],
        [closeBtn.heightAnchor constraintEqualToConstant:31],
    ]];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:closeWrap];

    NSDictionary *config = BDSLaunchConfig();
    self.enabledSwitch = [[UISwitch alloc] init];
    self.enabledSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    self.enabledSwitch.on = [config[@"enabled"] boolValue];
    [self.enabledSwitch addTarget:self action:@selector(switchChanged) forControlEvents:UIControlEventValueChanged];

    self.closeEnabledSwitch = [[UISwitch alloc] init];
    self.closeEnabledSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    self.closeEnabledSwitch.on = [config[@"closeEnabled"] boolValue];
    [self.closeEnabledSwitch addTarget:self action:@selector(switchChanged) forControlEvents:UIControlEventValueChanged];

    NSInteger minM = [config[@"closeMinMinutes"] respondsToSelector:@selector(integerValue)] ? [config[@"closeMinMinutes"] integerValue] : 120;
    NSInteger maxM = [config[@"closeMaxMinutes"] respondsToSelector:@selector(integerValue)] ? [config[@"closeMaxMinutes"] integerValue] : 180;
    if (minM < 1) minM = 1;
    if (maxM < minM) maxM = minM;
    self.minDurationField = [self makeDurationFieldWithValue:minM];
    self.maxDurationField = [self makeDurationFieldWithValue:maxM];

    self.clockSlots = [[BDSClockSlotsView alloc] initWithFrame:CGRectZero];
    [self.clockSlots setStartHour:[config[@"startHour"] integerValue]
                      startMinute:[config[@"startMinute"] integerValue]
                          endHour:[config[@"endHour"] integerValue]
                        endMinute:[config[@"endMinute"] integerValue]];
    __weak BDSLaunchSchedulePage *weakSelf = self;
    self.clockSlots.onChanged = ^{
        [weakSelf scheduleAutoSave];
    };
    self.clockSlots.onFinishEditing = ^{
        [weakSelf flushPendingAutoSave];
    };
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.recordTimer invalidate];
    self.recordTimer = [NSTimer scheduledTimerWithTimeInterval:5 target:self selector:@selector(refreshRecord) userInfo:nil repeats:YES];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self flushPendingAutoSave];
    [self.recordTimer invalidate];
    self.recordTimer = nil;
}

- (void)goBackTapped {
    [self.view endEditing:YES];
    [self flushPendingAutoSave];
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)closeManagerApp {
    [self.view endEditing:YES];
    [self flushPendingAutoSave];
    notify_post("com.bds.closemanager");
    // 兜底：若亮屏模块尚未加载，0.8 秒后本地退回桌面并结束进程
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIApplication *app = UIApplication.sharedApplication;
        SEL suspendSel = NSSelectorFromString(@"suspend");
        if ([app respondsToSelector:suspendSel]) {
            ((void (*)(id, SEL))objc_msgSend)(app, suspendSel);
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            exit(0);
        });
    });
}

- (void)finishDurationEditing {
    [self.view endEditing:YES];
    [self normalizeDurationFields];
    [self persistScheduleReroll:NO];
}

- (void)durationEditingEnded {
    [self normalizeDurationFields];
    [self persistScheduleReroll:NO];
}

- (void)normalizeDurationFields {
    NSDictionary *saved = BDSLaunchConfig();
    NSInteger savedMin = [saved[@"closeMinMinutes"] respondsToSelector:@selector(integerValue)] ? [saved[@"closeMinMinutes"] integerValue] : 120;
    NSInteger savedMax = [saved[@"closeMaxMinutes"] respondsToSelector:@selector(integerValue)] ? [saved[@"closeMaxMinutes"] integerValue] : 180;
    NSString *minStr = [self.minDurationField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSString *maxStr = [self.maxDurationField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSInteger minM = minStr.length ? minStr.integerValue : savedMin;
    NSInteger maxM = maxStr.length ? maxStr.integerValue : savedMax;
    if (minM < 1) minM = 1;
    if (minM > 1440) minM = 1440;
    if (maxM < minM) maxM = minM;
    if (maxM > 1440) maxM = 1440;
    self.minDurationField.text = [NSString stringWithFormat:@"%ld", (long)minM];
    self.maxDurationField.text = [NSString stringWithFormat:@"%ld", (long)maxM];
}

- (void)scheduleAutoSave {
    [self.autoSaveTimer invalidate];
    self.autoSaveTimer = [NSTimer scheduledTimerWithTimeInterval:0.8 target:self selector:@selector(autoSaveFired) userInfo:nil repeats:NO];
}

- (void)autoSaveFired {
    self.autoSaveTimer = nil;
    [self persistScheduleReroll:NO];
}

- (void)flushPendingAutoSave {
    [self.autoSaveTimer invalidate];
    self.autoSaveTimer = nil;
    [self normalizeDurationFields];
    [self persistScheduleReroll:NO];
}

- (void)switchChanged {
    [self.autoSaveTimer invalidate];
    self.autoSaveTimer = nil;
    [self persistScheduleReroll:NO];
}

- (void)rerollTapped {
    [self.view endEditing:YES];
    [self.autoSaveTimer invalidate];
    self.autoSaveTimer = nil;
    [self normalizeDurationFields];
    [self persistScheduleReroll:YES];
}

- (void)persistScheduleReroll:(BOOL)forceReroll {
    NSDictionary *saved = BDSLaunchConfig();
    NSString *savedRange = [saved[@"rangeText"] isKindOfClass:NSString.class] && [saved[@"rangeText"] length] ? saved[@"rangeText"] : @"09:00-12:00";
    NSInteger start = [saved[@"startHour"] integerValue] * 60 + [saved[@"startMinute"] integerValue];
    NSInteger end = [saved[@"endHour"] integerValue] * 60 + [saved[@"endMinute"] integerValue];
    NSString *rangeText = savedRange;

    NSString *slotText = [self.clockSlots formattedRangeString];
    NSInteger slotStart = 0, slotEnd = 0;
    if ([self.clockSlots isRangeValidWithMessage:nil] && BDSParseLaunchRange(slotText, &slotStart, &slotEnd) && slotEnd >= slotStart) {
        rangeText = slotText;
        start = slotStart;
        end = slotEnd;
    }

    NSInteger minM = [saved[@"closeMinMinutes"] respondsToSelector:@selector(integerValue)] ? [saved[@"closeMinMinutes"] integerValue] : 120;
    NSInteger maxM = [saved[@"closeMaxMinutes"] respondsToSelector:@selector(integerValue)] ? [saved[@"closeMaxMinutes"] integerValue] : 180;
    NSString *minStr = [self.minDurationField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSString *maxStr = [self.maxDurationField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (minStr.length && maxStr.length) {
        NSInteger parsedMin = minStr.integerValue;
        NSInteger parsedMax = maxStr.integerValue;
        if (parsedMin >= 1 && parsedMin <= 1440 && parsedMax >= parsedMin && parsedMax <= 1440) {
            minM = parsedMin;
            maxM = parsedMax;
        }
    }

    BOOL enabled = self.enabledSwitch.on;
    BOOL closeEnabled = self.closeEnabledSwitch.on;
    NSString *savedPlannedDay = [saved[@"plannedDay"] isKindOfClass:NSString.class] ? saved[@"plannedDay"] : @"";
    NSString *savedPlannedText = [saved[@"plannedText"] isKindOfClass:NSString.class] ? saved[@"plannedText"] : @"";
    NSInteger savedPlannedHour = [saved[@"plannedHour"] respondsToSelector:@selector(integerValue)] ? [saved[@"plannedHour"] integerValue] : -1;
    NSInteger savedPlannedMinute = [saved[@"plannedMinute"] respondsToSelector:@selector(integerValue)] ? [saved[@"plannedMinute"] integerValue] : -1;

    BOOL rangeChanged = ![rangeText isEqualToString:savedRange];
    BOOL needsPlan = forceReroll || rangeChanged || !savedPlannedText.length;
    if (!needsPlan && enabled && ![saved[@"enabled"] boolValue]) {
        NSString *today = BDSLaunchDayKey(NSDate.date);
        NSDateComponents *nowParts = [BDSLaunchCalendar() components:NSCalendarUnitHour|NSCalendarUnitMinute fromDate:NSDate.date];
        NSInteger nowMin = nowParts.hour * 60 + nowParts.minute;
        if (!savedPlannedDay.length || [savedPlannedDay compare:today] == NSOrderedAscending ||
            ([savedPlannedDay isEqualToString:today] && savedPlannedHour >= 0 && savedPlannedMinute >= 0 &&
             savedPlannedHour * 60 + savedPlannedMinute < nowMin)) {
            needsPlan = YES;
        }
    }

    NSString *plannedDay = savedPlannedDay;
    NSInteger plannedHour = savedPlannedHour;
    NSInteger plannedMinute = savedPlannedMinute;
    NSString *plannedText = savedPlannedText;
    if (needsPlan) {
        NSDate *when = BDSPickLaunchDate(start, end, NSDate.date);
        if (forceReroll && end > start && savedPlannedText.length) {
            for (int attempt = 0; attempt < 8; attempt++) {
                if (![BDSLaunchClockText(when) isEqualToString:savedPlannedText]) break;
                when = BDSPickLaunchDate(start, end, NSDate.date);
            }
        }
        NSDateComponents *parts = [BDSLaunchCalendar() components:NSCalendarUnitYear|NSCalendarUnitMonth|NSCalendarUnitDay|NSCalendarUnitHour|NSCalendarUnitMinute fromDate:when];
        plannedDay = BDSLaunchDayKey(when);
        plannedHour = parts.hour;
        plannedMinute = parts.minute;
        plannedText = BDSLaunchClockText(when);
    }

    NSMutableDictionary *config = [NSMutableDictionary dictionaryWithDictionary:@{
        @"enabled": @(enabled),
        @"rangeText": rangeText,
        @"startHour": @(start / 60),
        @"startMinute": @(start % 60),
        @"endHour": @(end / 60),
        @"endMinute": @(end % 60),
        @"closeEnabled": @(closeEnabled),
        @"closeMinMinutes": @(minM),
        @"closeMaxMinutes": @(maxM),
    }];
    if (plannedDay.length && plannedHour >= 0 && plannedMinute >= 0 && plannedText.length) {
        config[@"plannedDay"] = plannedDay;
        config[@"plannedHour"] = @(plannedHour);
        config[@"plannedMinute"] = @(plannedMinute);
        config[@"plannedText"] = plannedText;
    }
    if ([config writeToFile:BDSLaunchConfigPath atomically:YES]) {
        chmod(BDSLaunchConfigPath.fileSystemRepresentation, 0666);
    }

    if (needsPlan || !closeEnabled) {
        BDSUpdateLaunchState(^(NSMutableDictionary *state) {
            if (needsPlan) {
                [state removeObjectsForKeys:@[@"lastWindow", @"lastError", @"wakeTried", @"wakePosted",
                    @"wakeHeardText", @"wakeScreenText", @"wakeUnlockedText", @"wakeSystemText",
                    @"wakeLockedBeforeText", @"wakeLockedAfterText", @"wakeOpenText"]];
            }
            if (!closeEnabled) {
                BDSClearClosePlan(state);
            }
        });
    }
    [self refreshRecord];
}

- (void)updateStatusLabel {
    if (!self.statusLabel) return;
    NSDictionary *state = [NSDictionary dictionaryWithContentsOfFile:BDSLaunchStatePath];
    NSDate *daemonBeat = [state[@"daemonHeartbeat"] isKindOfClass:NSDate.class] ? state[@"daemonHeartbeat"] : nil;
    BOOL daemonAlive = daemonBeat && [NSDate.date timeIntervalSinceDate:daemonBeat] < 30;
    BOOL wakeReady = BDSWakeModuleLoaded(state, nil);
    if (daemonAlive && wakeReady) {
        self.statusLabel.text = @"后台在跑 · 亮屏已加载";
        self.statusLabel.textColor = UIColor.systemGreenColor;
    } else if (daemonAlive) {
        self.statusLabel.text = @"后台在跑 · 亮屏未生效";
        self.statusLabel.textColor = UIColor.systemOrangeColor;
    } else {
        self.statusLabel.text = @"后台未运行";
        self.statusLabel.textColor = UIColor.systemRedColor;
    }
}

- (void)refreshRecord {
    [self updateStatusLabel];
    if (self.tableView.numberOfSections > 3) {
        [self.tableView reloadSections:[NSIndexSet indexSetWithIndex:3] withRowAnimation:UITableViewRowAnimationNone];
    }
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 4;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 2) return 2;
    return 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 1) return @"随机启动范围";
    if (section == 2) return @"运行后定时关闭";
    if (section == 3) return @"启动与关闭记录";
    return nil;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    if (section == 0) return 2.0;
    return 22.0;
}

- (CGFloat)tableView:(UITableView *)tableView heightForFooterInSection:(NSInteger)section {
    return 0.01;
}

- (UIView *)tableView:(UITableView *)tableView viewForFooterInSection:(NSInteger)section {
    return [[UIView alloc] initWithFrame:CGRectZero];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;

    if (indexPath.section == 0) {
        UILabel *statusLabel = [[UILabel alloc] init];
        statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
        statusLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
        statusLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        self.statusLabel = statusLabel;
        [self updateStatusLabel];

        UILabel *startLabel = [[UILabel alloc] init];
        startLabel.translatesAutoresizingMaskIntoConstraints = NO;
        startLabel.text = @"到点启动";
        startLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
        startLabel.textColor = UIColor.labelColor;
        [startLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [statusLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

        [self.enabledSwitch removeFromSuperview];
        [cell.contentView addSubview:statusLabel];
        [cell.contentView addSubview:startLabel];
        [cell.contentView addSubview:self.enabledSwitch];
        [NSLayoutConstraint activateConstraints:@[
            [statusLabel.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16],
            [statusLabel.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
            [statusLabel.trailingAnchor constraintLessThanOrEqualToAnchor:startLabel.leadingAnchor constant:-8],
            [self.enabledSwitch.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-16],
            [self.enabledSwitch.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
            [startLabel.trailingAnchor constraintEqualToAnchor:self.enabledSwitch.leadingAnchor constant:-8],
            [startLabel.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
            [cell.contentView.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        ]];
        return cell;
    }

    if (indexPath.section == 1) {
        [self.clockSlots removeFromSuperview];
        [cell.contentView addSubview:self.clockSlots];
        [NSLayoutConstraint activateConstraints:@[
            [self.clockSlots.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor],
            [self.clockSlots.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor],
            [self.clockSlots.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor],
            [self.clockSlots.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor],
        ]];
        return cell;
    }

    if (indexPath.section == 2 && indexPath.row == 0) {
        UILabel *titleLabel = [[UILabel alloc] init];
        titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        titleLabel.text = @"到时关极速并锁屏";
        titleLabel.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightRegular];
        titleLabel.textColor = UIColor.labelColor;
        [self.closeEnabledSwitch removeFromSuperview];
        [cell.contentView addSubview:titleLabel];
        [cell.contentView addSubview:self.closeEnabledSwitch];
        [NSLayoutConstraint activateConstraints:@[
            [titleLabel.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16],
            [titleLabel.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
            [self.closeEnabledSwitch.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-16],
            [self.closeEnabledSwitch.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
            [cell.contentView.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        ]];
        return cell;
    }

    if (indexPath.section == 2 && indexPath.row == 1) {
        UILabel *titleLabel = [[UILabel alloc] init];
        titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        titleLabel.text = @"运行时长";
        titleLabel.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightRegular];
        titleLabel.textColor = UIColor.labelColor;

        UILabel *dash = [[UILabel alloc] init];
        dash.translatesAutoresizingMaskIntoConstraints = NO;
        dash.text = @"–";
        dash.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
        dash.textColor = UIColor.secondaryLabelColor;

        UILabel *unit = [[UILabel alloc] init];
        unit.translatesAutoresizingMaskIntoConstraints = NO;
        unit.text = @"分钟";
        unit.font = [UIFont systemFontOfSize:13 weight:UIFontWeightRegular];
        unit.textColor = UIColor.secondaryLabelColor;

        [self.minDurationField removeFromSuperview];
        [self.maxDurationField removeFromSuperview];
        [cell.contentView addSubview:titleLabel];
        [cell.contentView addSubview:self.minDurationField];
        [cell.contentView addSubview:dash];
        [cell.contentView addSubview:self.maxDurationField];
        [cell.contentView addSubview:unit];
        [NSLayoutConstraint activateConstraints:@[
            [titleLabel.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16],
            [titleLabel.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
            [unit.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-16],
            [unit.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
            [self.maxDurationField.trailingAnchor constraintEqualToAnchor:unit.leadingAnchor constant:-6],
            [self.maxDurationField.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
            [dash.trailingAnchor constraintEqualToAnchor:self.maxDurationField.leadingAnchor constant:-6],
            [dash.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
            [self.minDurationField.trailingAnchor constraintEqualToAnchor:dash.leadingAnchor constant:-6],
            [self.minDurationField.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
            [cell.contentView.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        ]];
        return cell;
    }

    // Section 3: 启动与关闭记录（本次启动 + 重抽 + 仅倒计时中显示的预计关闭 + 最近 5 条开/关记录）
    NSDictionary *config = BDSLaunchConfig();
    NSDictionary *state = [NSDictionary dictionaryWithContentsOfFile:BDSLaunchStatePath];
    NSString *planned = [config[@"plannedText"] isKindOfClass:NSString.class] ? config[@"plannedText"] : @"";
    BOOL closeOn = [config[@"closeEnabled"] boolValue];
    NSDate *closeAt = (closeOn && [state[@"closePlannedAt"] isKindOfClass:NSDate.class]) ? state[@"closePlannedAt"] : nil;
    NSInteger closeMins = [state[@"closeDurationMinutes"] respondsToSelector:@selector(integerValue)] ? [state[@"closeDurationMinutes"] integerValue] : 0;

    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 3;

    UIView *topRow = [[UIView alloc] init];
    topRow.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *planHead = [[UILabel alloc] init];
    planHead.translatesAutoresizingMaskIntoConstraints = NO;
    planHead.text = @"本次启动";
    planHead.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightRegular];
    planHead.textColor = UIColor.secondaryLabelColor;

    UILabel *planValue = [[UILabel alloc] init];
    planValue.translatesAutoresizingMaskIntoConstraints = NO;
    if (planned.length) {
        planValue.text = planned;
        planValue.font = [UIFont monospacedDigitSystemFontOfSize:14 weight:UIFontWeightSemibold];
        planValue.textColor = UIColor.systemRedColor;
    } else {
        planValue.text = @"开启后自动抽取";
        planValue.font = [UIFont systemFontOfSize:13 weight:UIFontWeightRegular];
        planValue.textColor = UIColor.secondaryLabelColor;
    }

    UIButton *rerollBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    rerollBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [rerollBtn setTitle:@"重抽" forState:UIControlStateNormal];
    rerollBtn.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    rerollBtn.backgroundColor = [UIColor.systemBlueColor colorWithAlphaComponent:0.12];
    rerollBtn.layer.cornerRadius = 8;
    rerollBtn.layer.borderWidth = 1;
    rerollBtn.layer.borderColor = UIColor.systemBlueColor.CGColor;
    [rerollBtn addTarget:self action:@selector(rerollTapped) forControlEvents:UIControlEventTouchUpInside];

    [topRow addSubview:planHead];
    [topRow addSubview:planValue];
    [topRow addSubview:rerollBtn];
    [NSLayoutConstraint activateConstraints:@[
        [planHead.leadingAnchor constraintEqualToAnchor:topRow.leadingAnchor],
        [planHead.topAnchor constraintEqualToAnchor:topRow.topAnchor],
        [planValue.leadingAnchor constraintEqualToAnchor:topRow.leadingAnchor],
        [planValue.topAnchor constraintEqualToAnchor:planHead.bottomAnchor constant:2],
        [planValue.bottomAnchor constraintEqualToAnchor:topRow.bottomAnchor],
        [rerollBtn.trailingAnchor constraintEqualToAnchor:topRow.trailingAnchor],
        [rerollBtn.centerYAnchor constraintEqualToAnchor:topRow.centerYAnchor],
        [rerollBtn.widthAnchor constraintEqualToConstant:51],
        [rerollBtn.heightAnchor constraintEqualToConstant:29],
        [planValue.trailingAnchor constraintLessThanOrEqualToAnchor:rerollBtn.leadingAnchor constant:-8],
    ]];
    [stack addArrangedSubview:topRow];

    if (closeAt) {
        UILabel *closeLabel = [[UILabel alloc] init];
        closeLabel.font = [UIFont monospacedDigitSystemFontOfSize:12.5 weight:UIFontWeightSemibold];
        closeLabel.textColor = UIColor.systemRedColor;
        closeLabel.text = closeMins > 0
            ? [NSString stringWithFormat:@"预计关闭 %@（%ld分）", BDSLaunchClockText(closeAt), (long)closeMins]
            : [NSString stringWithFormat:@"预计关闭 %@", BDSLaunchClockText(closeAt)];
        [stack addArrangedSubview:closeLabel];
    }

    UILabel *logHead = [[UILabel alloc] init];
    logHead.text = @"最近记录（最近 5 条）";
    logHead.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightRegular];
    logHead.textColor = UIColor.secondaryLabelColor;
    [stack addArrangedSubview:logHead];
    [stack setCustomSpacing:7 afterView:closeAt ? stack.arrangedSubviews[1] : topRow];

    NSArray<NSString *> *log = BDSRecentLaunches(state);
    if (!log.count) {
        UILabel *empty = [[UILabel alloc] init];
        empty.text = @"还没有";
        empty.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular];
        empty.textColor = UIColor.secondaryLabelColor;
        [stack addArrangedSubview:empty];
    } else {
        for (NSString *line in log) {
            BOOL isClose = [line hasSuffix:@" 关了"];
            NSString *ts = line;
            if (isClose && line.length > 3) ts = [line substringToIndex:line.length - 3];
            else if ([line hasSuffix:@" 开了"] && line.length > 3) ts = [line substringToIndex:line.length - 3];

            UIStackView *rowStack = [[UIStackView alloc] init];
            rowStack.axis = UILayoutConstraintAxisHorizontal;
            rowStack.alignment = UIStackViewAlignmentFirstBaseline;
            UILabel *tsLabel = [[UILabel alloc] init];
            tsLabel.text = ts;
            tsLabel.font = [UIFont monospacedDigitSystemFontOfSize:13.5 weight:UIFontWeightRegular];
            tsLabel.textColor = UIColor.labelColor;
            UILabel *tagLabel = [[UILabel alloc] init];
            tagLabel.text = isClose ? @"关了" : @"开了";
            tagLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightMedium];
            tagLabel.textColor = isClose ? UIColor.systemBlueColor : UIColor.systemGreenColor;
            tagLabel.textAlignment = NSTextAlignmentRight;
            [tagLabel setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
            [rowStack addArrangedSubview:tsLabel];
            [rowStack addArrangedSubview:tagLabel];
            [stack addArrangedSubview:rowStack];
        }
    }

    if (planned.length && [state[@"wakeTried"] isEqualToString:planned]) {
        NSString *open = [state[@"wakeOpenText"] isKindOfClass:NSString.class] ? state[@"wakeOpenText"] : @"";
        if ([open hasPrefix:@"没开"]) {
            UILabel *err = [[UILabel alloc] init];
            err.numberOfLines = 0;
            err.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular];
            err.textColor = UIColor.systemRedColor;
            err.text = [NSString stringWithFormat:@"本次打开失败：%@", open];
            [stack addArrangedSubview:err];
        }
    }
    NSString *lastError = [state[@"lastError"] isKindOfClass:NSString.class] ? state[@"lastError"] : @"";
    if (lastError.length) {
        UILabel *err = [[UILabel alloc] init];
        err.numberOfLines = 0;
        err.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular];
        err.textColor = UIColor.systemRedColor;
        err.text = lastError;
        [stack addArrangedSubview:err];
    }

    [cell.contentView addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-16],
        [stack.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:9],
        [stack.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-9],
    ]];
    return cell;
}

@end

@interface BDSAppDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@end

@implementation BDSAppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    BDSManagerViewController *root = [[BDSManagerViewController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:root];
    self.window.rootViewController = navigation;
    [self.window makeKeyAndVisible];
    BDSStartLaunchTicker();
    return YES;
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        const char *probe = getenv("BDS_CRANE_PROBE");
        if (probe && probe[0] == '1') {
            void *handle = BDSLoadCraneLibrary();
            Class managerClass = NSClassFromString(@"CraneManager");
            if (handle && managerClass && [managerClass respondsToSelector:@selector(sharedManager)]) {
                (void)[managerClass sharedManager];
            }
            return 0;
        }
        return UIApplicationMain(argc, argv, nil, NSStringFromClass(BDSAppDelegate.class));
    }
}
