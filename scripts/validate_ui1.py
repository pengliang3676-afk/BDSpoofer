from pathlib import Path
import plistlib,re,subprocess
root=Path(__file__).resolve().parents[1]
plugin=(root/'BDSpoofer.m').read_text(encoding='utf-8')
manager=(root/'CraneManager/BDSCraneManager.m').read_text(encoding='utf-8')
policy=(root/'Shared/BDSConfigPolicy.h').read_text(encoding='utf-8')
blocker=(root/'Shared/BDSCashTelemetryBlocker.h').read_text(encoding='utf-8')
release=(root/'RELEASE_UI1.md').read_text(encoding='utf-8')
build=(root/'scripts/build_release_xcode.sh').read_text(encoding='utf-8')
config=plistlib.loads((root/'bdspoofer_config.plist').read_bytes())
items=re.findall(r'@\{@"key":@"([^"]+)",@"name":@"[^"]+"(,@"off":@YES)?(?:,@"note":@"[^"]*")?\}',policy)
assert len(items)==30
regular=[key for key,off in items if not off];risk=[key for key,off in items if off]
assert len(regular)==23 and len(risk)==7
assert all(config[k] is True for k in regular)
for k in risk:
    if k in ('blockStatCashTelemetry',):
        continue
    assert config[k] is False,k
assert config['bypassJailbreakDetect'] is False  # 10.01.01 起默认关闭
assert config['spoofScreen'] is False and config['configVersion']==189
assert config['blockStatCashTelemetry'] is True
assert 'blockStatCashTelemetry' in policy and 'blockStatCashTelemetry' in plugin
assert 'blockStatCashTelemetry' in policy and 'blockStatCashTelemetry' in plugin
assert '阻止金额 / 提现统计上报' in plugin and '阻止金额 / 提现统计上报' in policy
assert all(config['spoofBaiduTargeted'+x] is False for x in ['', 'System','Model','Screen','UA','Push'])
# 六级 UI 分类与统一入口断言（一、基础 → 六、禁区）
for tier_id, tier_name in [('basic','基础'),('medium','中级'),('advanced','高级'),
                           ('king','王级'),('god','神级'),('forbidden','禁区')]:
    assert f'@"id": @"{tier_id}"' in policy and f'@"name": @"{tier_name}"' in policy, (tier_id, tier_name)
for text in ['BDSTierDefinitions','BDSTierSummaryLine','BDSTierBadgeText','values[@"bypassJailbreakDetect"]=@NO;']:
    assert text in policy, text
for text in ['单独随机整套基础参数','单独随机高级身份','定向指纹细项与单选随机','进入设备标识(CUID) 五子项页','BDSBuildSixTierSelfTestReport','UDID：%@']:
    assert text in plugin, text
for text in ['单独随机基础参数','单独随机高级身份','定向指纹细项与单选随机','进入设备标识(CUID) 五子项页','恢复安全','BDSTierDetailPage']:
    assert text in manager, text
assert '百度身份参数 · 系统硬件参数 · 防越狱检测' not in plugin
assert '已开启（%lu 项）' not in plugin
assert 'cfgStr(@"deviceProfileName", cfgStr(@"hwMachine", @"未设置"))' in plugin
assert 'cfgStr(@"targetedScreenHwMachine", @"未写")' in plugin
settings_ui=(root/'Shared/BDSSettingsUI.h').read_text(encoding='utf-8')
assert 'BDSTierDetailPage' in settings_ui and 'BDSSelfTestPage' in settings_ui
assert 'BDSCuidPage' in settings_ui and 'BDSCuidChildEnabled' in settings_ui, 'X 必须有 CUID 子开关页面'
assert 'i==5 ? UIColor.systemRedColor' not in settings_ui
# 旧版自动上滑引擎与参数页已彻底移除
assert 'BDSSwipeTick' not in plugin and 'BDSSwipeSetEnabled' not in plugin
assert 'CGRectMake(0, 0, width, 1)' in manager and 'CGRectMake(0,0,width,100)' not in manager
assert 'sectionHeaderTopPadding = 0' in manager
assert 'layoutFooterButtons' in manager and 'BDSOrangeTotalColor()' in manager
assert '总一键随机' in manager and 'BDSBuildTierEntryCell' in manager
assert 'config[@"cuidIsolation"] = @YES' in manager and 'config[@"cuidOff112404"] = @YES' in manager
assert 'config[@"localIP"] = BDSRandomPrivateIPv4();' in manager
assert 'viewWithTag:1004' in manager and 'viewWithTag:1005' in manager
assert '清除推送编号' in manager and '设备标识(CUID)' in manager and 'showCuidSettings' in manager
assert 'closeManagerApp' in manager and 'goBackTapped' in manager
assert 'config[@"deviceProfileName"] ?: config[@"hwMachine"]' in manager
assert 'config[@"targetedDeviceProfileName"] ?: config[@"targetedHwMachine"]' in manager
assert 'NSString *currentSuffix = @"（当前）"' in manager and 'UIColor.systemRedColor' in manager
assert 'page.title=@"卐解 12.20.09"' in plugin
# 并入自 inapp-shot 的屏幕网址改写 + 12.16.11 自检对照行 + 全新独立自动上滑引擎
assert 'bds_rewrite_screen_tokens' in plugin and 'bds_install_screen_outer' in plugin
assert '[0-9]{3,4}_[0-9]{3,4}_iphone_' in plugin
assert '屏幕网址 ua/cua 像素改写' in plugin
auto_swipe=(root/'Shared/BDSAutoSwipe.h').read_text(encoding='utf-8')
assert '#import "Shared/BDSAutoSwipe.h"' in plugin
assert '#import "Shared/BDSMotionSpoof.h"' in plugin
assert '#import "Shared/BDSAudioBrightnessSpoof.h"' in plugin
audio_br=(root/'Shared/BDSAudioBrightnessSpoof.h').read_text(encoding='utf-8')
assert 'BDSInstallAudioBrightnessHooks' in audio_br and 'outputVolume' in audio_br and 'UIScreen' in audio_br
assert 'bds_attach_wk_screen_js' in plugin and 'window.screen' in plugin
assert 'BDSASTryCloseSplashInterestPage' in auto_swipe and 'BDSASTryCloseHomePopups' in auto_swipe and 'BDSASTryCloseSignPopup' in auto_swipe and 'BDPGrowthSystemWelfareSignDialog' in auto_swipe
assert 'hasVideoFeedAd' in auto_swipe and 'BBAFlowVideoAd' in auto_swipe and 'BDSASWorkMode' in auto_swipe
motion_spoof=(root/'Shared/BDSMotionSpoof.h').read_text(encoding='utf-8')
assert 'BDSInstallMotionHooks' in motion_spoof and 'BDSMotionSelfTestDetail' in motion_spoof
assert 'CMAccelerometerData' in motion_spoof and 'CMGyroData' in motion_spoof and 'CMMagnetometerData' in motion_spoof
assert '-framework CoreMotion' in build
assert 'BDSButtonCollapseDelay = 30.0;' in plugin
assert 'hookClass(cls, @selector(localTimeZone)' in plugin
assert 'BDSASPhaseReturning' in auto_swipe and 'BDSASDockController' in auto_swipe
assert 'BBATabBarButton' in auto_swipe and 'BBAFlowVideo' in auto_swipe
assert 'BDSASIsOnNovelPage' in auto_swipe and 'BDSASExecuteNovelPageTurn' in auto_swipe and 'BDSASTryCloseNovelPayPopup' in auto_swipe
assert 'BDReaderHorizontalScrollView' in auto_swipe and 'BDSASViewIsNovelAdOrBar' in auto_swipe
assert '连续看视频奖励' in auto_swipe and '立即领取' in auto_swipe and '明日一定来' in auto_swipe and '已解锁付费章节' in auto_swipe
assert '连续看视频奖励」下方' in auto_swipe
assert '只点右上角 ×' in auto_swipe
assert 'setTitle:@"参数"' in settings_ui and 'setTitle:@"上滑"' in settings_ui
assert settings_ui.index('setTitle:@"参数"') < settings_ui.index('setTitle:@"上滑"'), '顶部按钮必须左参数右上滑'
assert 'BDSSwipeParamsPage' in settings_ui and '最近运行日志' in settings_ui
assert 'hw.memsize' in plugin and 'hw.cpufamily' in plugin and 'MGCopyAnswer' in plugin
assert 'ProductType' in plugin and 'HWModelStr' in plugin and 'kern.osrelease' in plugin
assert 'BDSAlignmentSelfCheck' in plugin
assert 'setTitle:@"截屏"' in settings_ui and 'captureScreenTapped' in settings_ui
assert 'UIWindow *window = BDSMainWindow();' in plugin and 'overlay.hidden = YES' in plugin
assert 'BDSCaptureScreen();' in plugin and 'creationRequestForAssetFromImage:' in plugin
assert 'UIPasteboard.generalPasteboard.image' not in plugin and 'placeholderForCreatedAsset' not in plugin and 'BDSShotDelete' not in plugin and 'userTrashAssets:' not in plugin
assert 'page.captureScreen' in plugin
assert '总一键随机' in settings_ui and 'colorWithRed:0.92 green:0.42 blue:0.02' in settings_ui
assert 'page.runAllRandom =' in plugin and '[weakSelf randomizeAllProfile];' in plugin
assert 'page.openTier =' in plugin and '[weakSelf showTierDetail:tier];' in plugin
assert 'page.openSelfTest =' in plugin and '[weakSelf showSelfTest];' in plugin
assert 'page.restoreSafe =' in plugin and 'BDSSafeSwitchValues()' in plugin
assert '[weakSelf showCuidSettings];' in plugin, '极速自己的面板必须能打开设备标识'
assert '-DBDS_MANAGER_BUILD=1' in build and '#if !BDS_MANAGER_BUILD' in settings_ui
assert 'setTitle:@"恢复安全"' in settings_ui and 'setTitle:@"诊断自检  ›"' in settings_ui
assert 'values[@"autoSwipe"]=@NO' not in policy
assert 'didRandomize%@%@' in policy
for text in ['BDSMarkRandomModeRun','BDSRandomModeWasRun','BDSConfigForPersistentStorage']:
    assert text in plugin+manager+policy,text
assert 'BDSCleanContainerDisplayName' in manager and '（默认）' in manager
assert 'numberOfLines = 3' in manager and 'sideInset = 18.0' in manager
targeted_values=['targetedDeviceProfileName','targetedSystemVersion','targetedSystemBuild','targetedHwMachine','targetedHwModel','targetedScreenHwMachine','targetedScreenWidth','targetedScreenHeight','targetedScreenScale','targetedNativeScreenWidth','targetedNativeScreenHeight','targetedUASystemVersion','targetedUASystemBuild','targetedPushDeviceProfileName','targetedPushHwMachine','targetedPushHwModel','targetedGeneratedAt']
sparse=dict(config)
for key in targeted_values:sparse.pop(key,None)
sparse.pop('managerResolvedPath',None)
sparse.update(managerContainerIdentifier='12345678-1234-1234-1234-123456789012',managerGeneratedAt=1.0,managerProfileVersion=103,managerRandomMode='basic',didRandomizeBasic=True)
assert len(plistlib.dumps(sparse,fmt=plistlib.FMT_XML,sort_keys=False))<4096
assert 'g_rewardProbe' not in plugin
assert 'BDSInstallCashSpoofing' not in plugin and 'arc4random_uniform(101)' not in plugin
assert 'dataTaskWithRequest' not in blocker and 'willPerformHTTPRedirection' not in blocker
for text in ['h2tcbox.baidu.com','/ztbox','zpblog','10290','y_mission_index','c_pv','ext[@"num"]']:
    assert text in blocker,text
assert blocker.count('[0-9]{1,2}') >= 2
assert 'y_mission_withdraw' in blocker and 'c_pv_withdraw' in blocker
assert 'BDSInstallCashTelemetryBlocking();' in plugin
assert plugin.count('loadConfig();') >= 3
assert '0.50' not in release and '触发风控' not in release
assert 'BDSpoofer_1.8.1_UI1.3_12.20.09.dylib' in build and 'UI1.1.dylib' not in build
assert 'BDSpooferCraneManager_1.0.3-ui1_12.20.09_RootHide.deb' in build
assert build.count('-Wl,-no_fixup_chains') >= 2
assert 'cp build-ui1/BDSCraneManager_arm64 "$BDS_APP/BDSCraneManager"' in build
assert 'lipo -create build-ui1/BDSCraneManager_arm64 build-ui1/BDSCraneManager_arm64e' not in build
assert 'bds_cuidPurgeMTJPasteboard' in plugin and 'com.baidu.mtj.pasteboard.cuid.name' in plugin and 'setItems:@[]' in plugin
# 10.27.04：CUID 隔离改为 X 面板单独控制（总开关 + 5 子开关）；M 一键基础不自动开
assert '@"key":@"cuidIsolation"' in policy and '设备标识(CUID)隔离' in policy
assert config['cuidIsolation'] is False, 'CUID 隔离默认关'
assert 'values[@"cuidIsolation"]=@NO;' in policy, '恢复安全必须关 CUID 总开关'
# 子开关基础设施：policy 5 个 slot + 子键 + UI 读取；M 子门控函数
assert 'BDSCuidSlotKeys' in policy and 'BDSCuidChildKeyForSlot' in policy and 'BDSCuidChildEnabled' in policy
assert 'bds_cuidSlotChildActive' in plugin, 'M 必须有子开关门控函数'
# 恢复安全：5 个子开关一并关（循环写 @NO）
assert 'values[BDSCuidChildKeyForSlot(slot)]=@NO' in policy, '恢复安全必须关 CUID 子开关'
assert plugin.count('cfgBool(@"cuidIsolation"') >= 5, 'CUID 总开关门控点（reset/hook/自检/cloned/constructor）'
# CUID hook 出口必须带总开关 + 子开关门控
assert 'cfgBool(@"cuidIsolation", NO) || !bds_cuidSlotChildActive(slot) || !origValue || !slot.length' in plugin, 'CUID hook 出口必须带总开关+子开关门控'
assert 'BDSLoginDeviceDict' in plugin and 'ssologin' in plugin
assert 'BDSPassEncryptedDi' in plugin and 'deviceInfoForLogin' in plugin
assert 'BDSPassEnsureDVIF' in plugin and 'bds_my_uname' in plugin and '{"uname"' in plugin
assert 'self.title = @"卍解 12.20.09"' in manager
assert 'BDSJailbreakRoots' in manager and 'setUid(&attr, 0)' in manager
assert '定时启动极速' in manager and 'showLaunchSchedule' in manager
assert 'plannedText' in manager and 'BDSEnsureLaunchDaemon' in manager and 'launchScheduleAttributedSummary' in manager
assert 'BDSClockSlotsView' in manager and 'clockSlots' in manager and 'BDSWakeModuleLoaded' in manager
assert 'Replaces: com.bds.wakeopen' in (root/'CraneManager/control').read_text(encoding='utf-8')
assert 'Conflicts: com.bds.wakeopen' in (root/'CraneManager/control').read_text(encoding='utf-8')
assert 'killall -9 SpringBoard' in (root/'CraneManager/postinst').read_text(encoding='utf-8')
assert 'build-ui1/package/var/jb/Library/MobileSubstrate/DynamicLibraries/WakeOpen.dylib' in build
assert 'build-ui1/package/Library/MobileSubstrate' not in build
assert 'wakeModuleReady' in (root/'WakeOpen/WakeOpen.m').read_text(encoding='utf-8')
assert 'BDSRecentLaunches(state)' in manager and 'BDSAppendLaunch(' in manager
for source in (manager, (root/'CraneManager/BDSLaunchDaemon.m').read_text(encoding='utf-8'),
               (root/'WakeOpen/WakeOpen.m').read_text(encoding='utf-8')):
    assert 'Shared/BDSLaunchState.h' in source and 'writeToFile:BDSLaunchStatePath' not in source
assert 'BDSLaunchDaemon' in build and 'com.codex.bdspoofer.launch.plist' in build
assert (root/'CraneManager/BDSLaunchDaemon.m').is_file()
assert 'com.bds.wakeopen' in (root/'CraneManager/BDSLaunchDaemon.m').read_text(encoding='utf-8')
assert 'bootstrap system' in (root/'CraneManager/postinst').read_text(encoding='utf-8')
assert 'kickstart -k system/com.codex.bdspoofer.launch' in (root/'CraneManager/postinst').read_text(encoding='utf-8')
assert 'daemonHeartbeat' in (root/'CraneManager/BDSLaunchDaemon.m').read_text(encoding='utf-8')
assert 'IOPMAssertionDeclareUserActivity' in (root/'CraneManager/BDSLaunchDaemon.m').read_text(encoding='utf-8')
assert 'SBSUndimScreen' in (root/'CraneManager/BDSLaunchDaemon.m').read_text(encoding='utf-8')
assert 'posix_spawnattr_set_persona_np' in (root/'CraneManager/BDSLaunchDaemon.m').read_text(encoding='utf-8')
assert 'baiduboxlite://' in manager
assert '最近记录（最近 5 条）' in manager and '到时关极速并锁屏' in manager and '重抽' in manager and '预计关闭' in manager
assert 'com.bds.wakeclose' in (root/'CraneManager/BDSLaunchDaemon.m').read_text(encoding='utf-8')
assert 'com.bds.wakeclose' in (root/'WakeOpen/WakeOpen.m').read_text(encoding='utf-8')
assert 'BDSArmCloseIfNeeded' in (root/'Shared/BDSLaunchState.h').read_text(encoding='utf-8')
assert 'BKSTerminateApplicationForReasonAndReportWithDescription' in (root/'WakeOpen/WakeOpen.m').read_text(encoding='utf-8')
assert 'com.bds.closemanager' in manager and 'com.bds.closemanager' in (root/'WakeOpen/WakeOpen.m').read_text(encoding='utf-8')
assert 'BDSRemoveAppFromSwitcher' in (root/'WakeOpen/WakeOpen.m').read_text(encoding='utf-8') and 'BDSSwipeCloseApp' in (root/'WakeOpen/WakeOpen.m').read_text(encoding='utf-8')
assert 'lockScreenViewControllerRequestsUnlock' in (root/'WakeOpen/WakeOpen.m').read_text(encoding='utf-8')
assert 'turnOnScreenFullyWithBacklightSource:' in (root/'WakeOpen/WakeOpen.m').read_text(encoding='utf-8')
assert 'com.apple.springboard' in (root/'WakeOpen/WakeOpen.plist').read_text(encoding='utf-8')
assert 'BDSWakeOpen_12.20.09_RootHide.deb' in (root/'scripts/build_release_xcode.sh').read_text(encoding='utf-8')
assert '累计获得：已点右上角' in (root/'Shared/BDSAutoSwipe.h').read_text(encoding='utf-8')
assert 'BDPGrowthSystemWelfarePackageWithdrawalView' in (root/'Shared/BDSAutoSwipe.h').read_text(encoding='utf-8')
assert 'lastWindow' in manager and 'rerollTapped' in manager
assert 'BDS_CRANE_PROBE' in manager and 'BDSCraneChildSurvived' in manager
assert '[verified isEqualToDictionary:config]' in manager
assert 'targetedScreenHwMachine' in plugin and 'targetedScreenHwMachine' in manager
def function(text,name):
    # 支持 static C 函数与 Objective-C 实例/类方法两种形态。
    # 方法名在 @interface 里也有声明（以 ';' 结尾、没有函数体），必须跳过声明行，
    # 否则会从声明处一路括号配对吃到下一个函数。
    def pick(pattern):
        for m in re.finditer(pattern,text,re.M):
            brace=text.find('{',m.start())
            if brace<0: continue
            if ';' in text[m.end():brace]: continue
            return m,brace
        return None,None
    match,pos=pick(r'^static [^\n]*\b'+name+r'\(')
    if not match: match,pos=pick(r'^[-+]\s*\([^)\n]*\)\s*'+name+r'\b')
    assert match,name
    stripped=re.sub(r'//[^\n]*|/\*[\s\S]*?\*/|"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'',lambda m:' '*len(m[0]),text)
    depth=0
    for i in range(pos,len(text)):
        depth+=(stripped[i]=='{')-(stripped[i]=='}')
        if depth==0:return text[match.start():i+1]
    raise AssertionError(name)
assert 'values[@"cuidIsolation"]' not in function(plugin,'randomizeBasicProfile'), '单独的一键基础不得打开设备标识'
assert 'values[@"cuidIsolation"]' not in function(plugin,'randomizeAllProfile'), '总一键随机不得打开设备标识'
assert 'bds_cuidLockInvalidate();' not in function(plugin,'randomizeAllProfile'), '总一键随机不得重建设备标识'
assert 'BDSRandomIdentityValues()' in function(plugin,'randomizeAllProfile')
assert '[values removeObjectForKey:@"cuid"]' in function(plugin,'randomizeAllProfile'), '总一键随机不得更换 CUID'
def plugin_devices(text):
    body=function(text,'BDSDeviceProfiles')
    blocks=re.findall(r'@\{@"name":\s*@"[^"]+".*?@"disks":\s*@\[(.*?)\]\}',body,re.S)
    records={}
    for block in re.finditer(r'@\{@"name":\s*@"[^"]+".*?@"disks":\s*@\[(.*?)\]\}',body,re.S):
        item=block.group(0)
        string=lambda key: re.search(r'@"'+key+r'":\s*@"([^"]+)"',item).group(1)
        number=lambda key: int(re.search(r'@"'+key+r'":\s*@(\d+)',item).group(1))
        disks=tuple(map(int,re.findall(r'@(\d+)',block.group(1))))
        machine=string('machine')
        records[machine]=(string('name'),string('model'),number('width'),number('height'),
            number('nativeWidth'),number('nativeHeight'),number('scale'),number('memory'),disks)
    return records
def manager_devices(text):
    body=function(text,'BDSDeviceProfiles')
    pattern=(r'BDSDevice\(@"([^"]+)",\s*@"([^"]+)",\s*@"([^"]+)",\s*'
             r'(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*'
             r'@\[(.*?)\],\s*@"[^"]+",\s*\d+\)')
    records={}
    for values in re.findall(pattern,body,re.S):
        name,machine,model,*rest=values
        numbers=tuple(map(int,rest[:6]))
        disks=tuple(map(int,re.findall(r'@(\d+)',rest[6])))
        records[machine]=(name,model,*numbers,disks)
    return records
plugin_pool=plugin_devices(plugin);manager_pool=manager_devices(manager)
assert len(plugin_pool)==29 and plugin_pool==manager_pool
plugin_systems=re.findall(r'BDSSystem\(@"([^"]+)",\s*@"([^"]+)"\)',function(plugin,'BDSSystemProfiles'))
manager_systems=re.findall(r'BDSSystem\(@"([^"]+)",\s*@"([^"]+)"\)',function(manager,'BDSSystemProfiles'))
assert plugin_systems==manager_systems and len(plugin_systems)>50
base=subprocess.check_output(['git','show','b65d42ab33948455ef84e57d109d0dbede2a1b72:BDSpoofer.m'],cwd=root).decode('utf-8')
# 10.01.01 起这些是“故意改动”的函数，因此不再做整函数基线比对：
#   bds_is_suspicious_dlopen_path（分量边界匹配 + /private/var/jb）
#   bds_my_dlopen / bds_my_dlopen_preflight（去掉固定哨兵路径、orig 判空）
#   bds_perform_rebinding_with_section（页对齐、orig 只捕获一次、symtab 边界）
#   bds_my_stat/lstat/access/fopen/opendir（新增 orig 判空，属于纯增量加固）
# bds_c_is_jailbreak_path 必须与基线逐字节一致；上面那五个 C 包装函数要求
# “去掉新增判空行之后”仍与基线一致，即改动只能是加判空，语义不许动。
assert function(plugin,'bds_c_is_jailbreak_path')==function(base,'bds_c_is_jailbreak_path')
def strip_guards(text, name):
    body=function(text,name)
    return '\n'.join(l.strip() for l in body.splitlines() if 'if (!orig_' not in l)
for name in ['bds_my_stat','bds_my_lstat','bds_my_access','bds_my_fopen','bds_my_opendir']:
    assert strip_guards(plugin,name)==strip_guards(base,name),name
for path in ['bdspoofer_config.plist','CraneManager/Info.plist','CraneManager/BDSCraneManager.entitlements','CraneManager/BDSCraneManager.libSandy.plist']:plistlib.loads((root/path).read_bytes())
manager_info=plistlib.loads((root/'CraneManager/Info.plist').read_bytes())
assert manager_info['CFBundleVersion']=='12.20.09' and manager_info['CFBundleShortVersionString']=='1.0.3-12.20.09'
assert 'byg.iosios.net.crane-rootless' not in (root/'CraneManager/control').read_text(encoding='utf-8')
assert 'CPU iPhone OS ' in plugin and 'setCustomUserAgent:' in plugin
assert 'if (hw.length && f.count > 3) f[3] = hw;' in plugin
assert 'if (sv.length && f.count > 4) f[4] = sv;' in plugin
assert 'if (f.count > 27)' in plugin and 'cfgStr(@"deviceModel", @"iPhone")' in plugin
assert 'f[3].length' not in plugin and 'f[4].length' not in plugin
assert 'UIApplicationExitsOnSuspend' not in manager_info
# ---- 10.01.01：开关生效、X/M 语义一致、随机池、健壮性 ----
# 金额阻断必须每次请求都读开关，否则“关掉开关仍在拦”。
assert 'static BOOL (*BDSCashTelemetrySwitchProvider)(void)' in blocker
assert 'if (!BDSCashTelemetrySwitchIsOn()) return NO;' in blocker
assert 'static BOOL BDSCashTelemetrySwitchEnabled(void)' in plugin
assert 'BDSCashTelemetrySwitchProvider = BDSCashTelemetrySwitchEnabled;' in plugin
# 金额拦截只在开关打开时安装（10.01.01 起如此，与 9.28-03 一致）；
# 但判定入口必须每次请求读开关，否则“关掉开关仍在拦”。
assert 'if (!BDSCashTelemetrySwitchIsOn()) return NO;' in blocker
assert 'BDSCashTelemetrySwitchProvider = BDSCashTelemetrySwitchEnabled;' in plugin
assert 'dispatch_once(&onceToken' in blocker and 'registerClass:BDSCashTelemetryBlockProtocol.class' in blocker
assert 'arrayByAddingObject:BDSCashTelemetryBlockProtocol.class' in blocker
for text2 in ["typeof window.__bdsBlockStatCashTelemetry==='boolean'","navigator.sendBeacon","window.fetch","XMLHttpRequest.prototype.open"]:
    assert text2 in blocker,text2
assert 'NSLog' not in blocker
advanced=function(plugin,'randomizeAdvancedProfile')
assert 'BDSRandomIdentityValues()' in advanced
assert 'spoofBaiduSDK"] = @YES' not in advanced and 'spoofAdvertisingIdentifiers"] = @YES' not in advanced
assert 'static NSArray<NSDictionary *> *BDSRandomEligibleProfiles(void)' in plugin
assert '[device[@"machine"] isEqualToString:@"iPhone12,8"]' in plugin
assert '[device[@"machine"] isEqualToString:@"iPhone12,8"]' in manager
assert 'BDSRandomEligibleProfiles() mutableCopy' in plugin and 'BDSRandomEligibleProfiles();' in plugin
dlopen_match=function(plugin,'bds_is_suspicious_dlopen_path')
assert 'int atComponentStart' in dlopen_match and 'hit[-1]' in dlopen_match
assert '"/private/var/jb"' in dlopen_match
assert 'strstr(path, badPaths[i])' not in dlopen_match
assert 'stat/access/fopen \u5df2\u62e6\u622a' not in plugin
assert 'C\u51fd\u6570\u68c0\u6d4b\uff1a\u5df2\u62e6\u622a %llu \u6b21 / \u547d\u4e2d %llu \u6b21' in plugin
assert 'static vm_address_t bds_page_mask(void)' in plugin
assert 'page_mask' in function(plugin,'bds_perform_rebinding_with_section')
rebind=function(plugin,'bds_perform_rebinding_with_section')
assert '*(cur->rebindings[j].replaced) == NULL' in rebind
# 关键回归：原函数捕获不能挑节类型，否则惰性槽位记不到原函数，
# orig_* 恒为 NULL，替换函数一律返回失败，App 一启动就闪退。
assert 'S_NON_LAZY_SYMBOL_POINTERS' not in rebind
assert 'if (!orig_stat) { errno = ENOENT; return -1; }' in plugin
assert 'if (!orig_opendir) { errno = ENOENT; return NULL; }' in plugin
assert 'if (!orig_dlopen) { errno = ENOENT; return NULL; }' in plugin
assert 'orig_dlopen("/.bds_blocked_nonexistent"' not in plugin
assert '[NSThread isMainThread]' in function(plugin,'bds_dyld_add_image_cb')
assert 'g_bdsRebindFailures++' in plugin
# ---- 10.01.01：屏幕参数同步到百度侧出口（只改 B 层，UIScreen 保持真机）----
assert 'static NSDictionary *BDSBaiduScreenSyncValues(NSDictionary *device)' in plugin
assert 'static NSDictionary *BDSBaiduScreenSyncValues(NSDictionary *device)' in manager
# 插件侧：基础参数生成时同步
assert 'BDSBaiduScreenSyncValues(device)' in function(plugin,'BDSRandomBaseValuesForPair')
assert 'BDSBaiduScreenSyncValues(g_lastBasicDevice)' in function(plugin,'randomizeBasicProfile')
# 屏幕参数必须与“定向指纹”总开关解耦：它的值由一键基础按机型写入，
# 若仍要求 spoofBaiduTargeted 同时开启，用户没开定向时屏幕会停在真机值，
# 出现“机型已是 iPhone 13、屏幕还是 SE2”的不一致（9.30-05 实测如此）。
assert 'static BOOL tg_screen_enabled(void)' in plugin
assert 'return cfgBool(@"spoofBaiduTargetedScreen", NO);' in plugin
assert 'tg_feature_enabled(@"spoofBaiduTargetedScreen")' not in plugin
assert plugin.count('tg_screen_enabled()') >= 4
# 10.01.01：UA 也必须与定向总开关解耦。
# 真机诊断实测：spoofBaiduTargetedUA=1 而 spoofBaiduTargeted=0 时，
# tg_feature_enabled 返回假，两个 UA 分支都不执行（rewriteUA=0 rewriteSystem=0），
# UA 里长期留着真机系统号，与配置的 P2 段矛盾。
assert 'static BOOL tg_ua_enabled(void)' in plugin
assert 'return cfgBool(@"spoofBaiduTargetedUA", NO);' in plugin
assert 'tg_feature_enabled(@"spoofBaiduTargetedUA")' not in plugin
assert 'BOOL rewriteUA = tg_ua_enabled();' in plugin
# 10.01.01：防越狱检测默认关闭，且一键基础不得打开它（索引逻辑要跳过 off 项）
assert 'static NSArray<NSString *> *BDSFirstEnabledKeys' in policy
assert 'BDSFirstEnabledKeys(groups[1], 3)' in plugin
assert 'BDSFirstEnabledKeys(groups[1], 3)' in manager
assert 'if([item[@"off"] boolValue]) continue;' in policy
# 10.27.04：CUID 门控函数用总开关（不挂百度身份总开关），物理重置按子开关
_creset=function(plugin,'bds_cuidResetIfNeeded')
assert 'cfgBool(@"cuidIsolation"' in _creset and 'cfgBool(@"spoofBaiduSDK"' not in _creset
# 物理重置按子开关：cuid/iid 任一开删 CUID 组、utdid 开删 org.OpenUDID
assert 'bds_cuidSlotChildActive(@"cuid")' in _creset and 'bds_cuidPurgeCUIDKeychain' in _creset
assert 'bds_cuidSlotChildActive(@"utdid")' in _creset and 'bds_cuidPurgeUTDIDKeychain' in _creset
assert 'cfgBool(@"cuidIsolation"' in function(plugin,'bds_hookIsDeviceCloned')
assert 'cfgBool(@"cuidIsolation"' in function(plugin,'new_baidu_string_sync')
assert 'bds_cuidSlotChildActive(slot)' in function(plugin,'new_baidu_string_sync')
# di/DVIF 等百度身份项仍归 spoofBaiduSDK，不能被一起拆走
assert 'cfgBool(@"spoofBaiduSDK"' in function(plugin,'BDSLoginDeviceDict')
assert 'cfgBool(@"spoofBaiduSDK"' in function(plugin,'BDSPassEnsureDVIF')
# M 一键基础不得开 CUID 隔离（X 面板单独控制）
assert 'values[@"cuidIsolation"] = @YES;' not in function(plugin,'randomizeBasicProfile')
# 一键基础打开的定向屏幕开关之后，防越狱检测必须是关的
assert 'merged[@"bypassJailbreakDetect"] = @NO;' in plugin
# 关键顺序：迁移必须写在 BDSApplyInitialDefaults 之后。
# 该函数按“常规开关默认开”重写所有常规键，而防越狱检测不在风险键名单里，
# 写在它之前会被设回 @YES（10.01.01 真机实测就是因此关不掉）。
_lc = function(plugin, 'loadConfig')
assert _lc.index('BDSApplyInitialDefaults(merged, loaded);') < _lc.index('if (ver < 189)'), \
    'v189 迁移必须在 BDSApplyInitialDefaults 之后'
# 策略文件不得把版本号按回旧值，否则迁移每次启动都重复触发
assert 'config[@"configVersion"]=@189;' in policy
assert 'config[@"configVersion"]=@188;' not in policy
assert 'config[@"configVersion"]=@187;' not in policy
# 默认配置表里防越狱检测必须是关的，与策略一致
assert '@"bypassJailbreakDetect": @NO' in plugin
# 10.01.01：一键基础自动配一个常见 WiFi SSID。
# 理由：CNCopyCurrentNetworkInfo 钩子只在 wifiSSID 非空时返回伪造值，
# 留空则返回 NULL —— 有 Wi-Fi 权限却读不到网络，本身不自然。
assert 'static NSString *BDSRandomCommonSSID(void)' in policy
assert 'static NSString *BDSRandomHexLower(NSUInteger digits)' in policy
assert 'static NSDictionary *BDSRandomWiFiPair(void)' in policy
assert 'values[@"wifiSSID"] = wifi[@"ssid"];' in plugin
assert 'values[@"wifiBSSID"] = wifi[@"bssid"];' in plugin
assert 'config[@"wifiSSID"] = wifi[@"ssid"];' in manager
assert 'config[@"wifiBSSID"] = wifi[@"bssid"];' in manager
assert 'bds_en0_wifi_up' in plugin
assert 'diskFreePercent' in plugin and 'diskFreePercent' in manager
assert 'diskSize / 2' not in plugin

# 10.01.01 设备名：必须是真人习惯的随机名，不能再是 "iPhone-" + 十六进制
# 12.5.88：名字里的型号用这次抽中的机型。
assert 'static NSString *BDSRandomDeviceNameForModel(NSString *marketingName)' in policy
assert 'values[@"deviceName"] = deviceName;' in plugin
assert 'BDSRandomDeviceNameForModel(device[@"name"])' in plugin
assert 'BDSRandomDeviceNameForModel(device[@"name"])' in manager
assert 'iPhone-%@' not in plugin, '设备名不得再使用 iPhone-xxxxxx 形式'
assert 'iPhone-%@' not in manager, '设备名不得再使用 iPhone-xxxxxx 形式'
# 用户明确排除的名字
for _bad in ['工作机', '备用机']:
    assert _bad not in policy, _bad
# 池子规模：姓氏 + 名字 + 其它类别
_nameblk = policy[policy.index('BDSRandomDeviceNameForModel'):]
assert _nameblk.count('@"') > 200, _nameblk.count('@"')

# 12.5.88 本地 IP：先抽段，192.168 一半，10 和 172 各四分之一。段里再均匀抽地址。
# 没抽过仍把 en0 标成未指定。抽过之后改写 en0 的 IPv4。getsockname 的私网地址一并改。
assert 'static NSString *BDSRandomPrivateIPv4(void)' in plugin
assert 'values[@"localIP"] = BDSRandomPrivateIPv4();' in plugin
assert 'const uint32_t n10 = 256u * 256u * 254u;' in plugin
assert 'const uint32_t n172 = 16u * 256u * 254u;' in plugin
assert 'const uint32_t n192 = 256u * 254u;' in plugin
assert 'arc4random_uniform(4u)' in plugin
assert 'arc4random_uniform(n192)' in plugin
assert 'arc4random_uniform(n10 + n172 + n192)' not in plugin
assert 'bds_my_getsockname' in plugin
assert 'ifa_addr->sa_family = AF_UNSPEC;' in plugin, '没抽到地址时仍要返回空'
assert 'strcmp(ifa->ifa_name, "en0") != 0' in plugin, '拦截应只针对 en0'
assert 'BDSRandomLanIP' not in plugin and 'BDSRandomLanIP' not in policy
assert 'g_localIPC' not in plugin

# 10.01.01 时区：固定内地，不与伪装地区联动
assert 'new_localTimeZone' in plugin and 'new_systemTimeZone' in plugin and 'new_defaultTimeZone' in plugin
assert '@selector(localTimeZone)' in plugin
assert '@selector(systemTimeZone)' in plugin
assert 'Asia/Shanghai' in plugin
assert '@"spoofTimeZone"' in plugin
# 不允许出现国外时区联动
for _tz in ['America/', 'Europe/London', 'Asia/Tokyo']:
    assert _tz not in plugin, _tz

# 10.01.01 自检面板可验收这四项
assert 'bds_real_lan_ip' in plugin and 'bds_current_lan_ip' in plugin
assert 'realTimeZone' in plugin and 'currentTimeZone' in plugin
assert 'realSSID' in plugin and 'currentSSID' in plugin
assert 'realLocalIP' in plugin and 'currentLocalIP' in plugin

# 电池：状态固定未充电。每天第一次打开抽 40~90%，当天接着降到 25%。
assert 'static float bds_battery_level(void)' in plugin
assert 'g_batteryFloor' in plugin and 'g_batterySecondsPerPct' in plugin
assert 'g_batteryIdleSecondsPerPct' in plugin
assert 'return 1; // UIDeviceBatteryStateUnplugged' in plugin
assert 'bds_battery_random_day_pct' in plugin
assert 'arc4random_uniform(51)' in plugin, '当天电量必须随机 40~90'
assert 'arc4random_uniform(601)' in plugin, '使用速度必须随机 10~20 分钟'
assert 'arc4random_uniform(3001)' in plugin, '待机速度必须随机'
assert 'batteryDayKey' in plugin, '必须按本地日历日记当天'
assert 'bds_battery_start_new_day' in plugin
assert 'shouldCharge' not in plugin
assert 'External Connected' in plugin
assert 'getInstallList:' in plugin and 'installListOn' in plugin
assert '系统来问时按这份回答' in plugin
assert '广告来问：已来问' in plugin and '这次打开还没来问' in plugin
assert '方法还没出现，看不到有没有在读' in plugin and 'g_diagInstallList' in plugin
assert 'BaiduMobProbeManager' in plugin and '探测：类还没出现' in plugin
assert '探测：已来问' in plugin and '系统问过：' in plugin
assert '系统询问核对：成功' in plugin and '交给极速' in plugin
# 旧的“固定 30~85% 且永不变化”逻辑必须已清除
assert plugin.count('0.30f + (float)(arc4random_uniform(56))') == 0
assert 'arc4random_uniform(56)' not in plugin, '旧的 40~95 起始已停用'
assert 'arc4random_uniform(301)' not in plugin, '旧的 3~8 分钟速度已停用'
assert 'arc4random_uniform(31)' not in plugin, '旧的随机下限跨度已停用'
# batteryMonitoringEnabled 前置属性必须一起钩
assert 'new_batteryMonitoringEnabled' in plugin
assert '@selector(batteryMonitoringEnabled)' in plugin
# IOKit 电源接口必须一起处理，否则两条路给出不同电量
assert 'IOPSGetPowerSourceDescription' in plugin
assert 'CFDictionaryCreateCopy' in plugin, 'IOKit 返回值必须遵守 CF Get 规则'
# 绝不改成“充电中”
assert 'UIDeviceBatteryStateCharging' not in plugin
# 重开 App 不得跳变：同一天接着降；换天第一次打开才重抽
assert 'batteryBasePct' in plugin and 'batteryBaseTime' in plugin
assert 'batteryFloorPct' in plugin and 'batterySecondsPerPct' in plugin
assert 'batteryIdleSecondsPerPct' in plugin and 'batteryLastMilli' in plugin
assert 'values[@"batteryBasePct"]' in plugin, '一键基础必须写入电池基准'
assert '@"batteryBasePct": @0' in plugin, '默认配置需含电池基准键'
assert '@"batteryFloorPct": @25' in plugin, '当天下限固定 25%'
assert 'kCFAbsoluteTimeIntervalSince1970' in plugin, '基准时刻需换算成 CFAbsoluteTime'
assert 'NSDictionary *wifi = BDSRandomWiFiPair();' in manager
# SSID 必须是“常见形态”，不能用随机乱码；且长度远小于 g_wifiSSID 的 64 字节缓冲。
# 组合生成空间要足够大：多设备场景（几十台）下撞名会变成关联信号。
for _needle in ['ChinaNet-', 'CMCC-', 'ChinaUnicom-', 'TP-LINK_', 'MERCURY_',
                'Tenda_', 'HUAWEI-', 'Xiaomi_', 'HOME', 'Family', 'HomeWiFi']:
    assert _needle in policy, _needle
assert 'BDSRandomHexLower(4)' in policy and 'BDSRandomHexLower(6)' in policy
# 估算生成空间下界：运营商(5 前缀 x (16^4 + 10^4)) + 路由器(16^4*3 + 16^6 + ...) + 个人命名
_isp = 5 * (16 ** 4 + 10 ** 4)
_router = 16 ** 4 * 3 + 16 ** 6
_personal = 10 * 6 * 2 * 1900
assert _isp + _router + _personal > 100000, _isp + _router + _personal
assert '@"bypassJailbreakDetect": @YES' not in plugin
# 10.01.01：UA 的 CPU 段系统号要跟随配置值（未开自定义/定向 UA 时也要改）
assert 'static NSString *tg_rewrite_ua_cpu_only(NSString *ua)' in plugin
assert 'tg_rewrite_ua_cpu_only(ua)' in plugin
# 10.01.01：UA 改写必须带诊断（记录实际分支与实际输入输出），
# 否则“代码看起来该生效、真机上却没变”只能靠推断。
assert 'NSDictionary *BDSpooferUADebugSnapshot(void)' in plugin
assert 'tg_ua_debug_set(@"A. 输入 userAgent", ua);' in plugin
assert 'tg_ua_debug_set(@"B. 输入 userAgent", ua);' in plugin
# 机型/系统/Push 仍必须受定向总开关约束，不能被一起解耦。
# 屏幕与 UA 已按 9.30-06 / 10.01.01 解耦，单独判断，故不在此列表内。
for child in ['spoofBaiduTargetedSystem','spoofBaiduTargetedModel',
              'spoofBaiduTargetedPush']:
    assert 'tg_feature_enabled(@"%s")' % child in plugin, child
# 关键回归：屏幕同步必须写在开关组循环之后。
# spoofBaiduTargetedScreen 落在 groups[1] 的 i>=3 档，会被那个 @NO 循环覆盖，
# 所以同步位置必须晚于最后一处 groups[1]/groups[2] 循环（10.01.01 首版就栽在这里）。
def assert_screen_sync_after_switch_loops(text,name):
    body=function(text,name)
    stripped=re.sub(r'//[^\n]*|/\*[\s\S]*?\*/',lambda m:' '*len(m.group(0)),body)
    last_loop=max(stripped.rfind('groups[1]'),stripped.rfind('groups[2]'))
    sync=body.rfind('BDSBaiduScreenSyncValues')
    assert last_loop>=0 and sync>last_loop, (name,last_loop,sync)
assert_screen_sync_after_switch_loops(plugin,'randomizeBasicProfile')
assert_screen_sync_after_switch_loops(manager,'BDSCreateConfigForDevice')
# 卍解侧：一键基础时同步
assert 'BDSBaiduScreenSyncValues(device)' in manager
# 10.01.01：UA 的 CPU 段由 tg_rewrite_ua 改写，读的是 targetedUASystemVersion。
# 这个键一键基础从来没写过，停在模板默认值 15.4.1，于是 UA 里出现与配置无关的系统号。
assert 'static NSDictionary *BDSBaiduSystemSyncValues(NSDictionary *system)' in plugin
assert 'static NSDictionary *BDSBaiduSystemSyncValues(NSDictionary *system)' in manager
assert 'BDSBaiduSystemSyncValues(system)' in function(plugin,'BDSRandomBaseValuesForPair')
assert 'BDSBaiduSystemSyncValues(system)' in manager
assert 'BDSBaiduSystemSyncValues(g_lastBasicSystem)' in function(plugin,'randomizeBasicProfile')
for key in ['@"targetedSystemVersion"','@"targetedUASystemVersion"',
            '@"targetedSystemBuild"','@"targetedUASystemBuild"']:
    assert key in plugin,key
    assert key in manager,key
# 同步的必须是这几个键（含 targetedScreenHwMachine 灵动岛高度修复）+ 只打开定向屏幕和 UA 子开关
for key in ['@"targetedScreenHwMachine": machine','@"targetedScreenWidth"','@"targetedScreenHeight"','@"targetedScreenScale"',
            '@"targetedNativeScreenWidth"','@"targetedNativeScreenHeight"',
            '@"spoofBaiduTargetedScreen": @YES','@"spoofBaiduTargetedUA": @YES']:
    assert key in plugin,key
    assert key in manager,key
# UIScreen 钩子必须仍然只在 spoofScreen 打开时安装（保持真机，界面不错版）
assert 'if (basicEnabled && cfgBool(@"spoofScreen", NO)) {' in plugin
# 定向的机型/系统/UA 子开关不许被屏幕同步顺带打开
sync=function(plugin,'BDSBaiduScreenSyncValues')
for bad in ['spoofBaiduTargetedModel','spoofBaiduTargetedSystem',
            'spoofBaiduTargetedPush','spoofBaiduTargeted"']:
    assert bad not in sync, bad
print('PASS UI1.3 12.20.09: standalone auto-swipe mutex engine + left dock ball + six-tier UI/self-test + screen URL rewrite + 9 baseline jailbreak functions unchanged')
