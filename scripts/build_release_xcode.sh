#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 scripts/validate_ui1.py
BDS_SDK=$(xcrun --sdk iphoneos --show-sdk-path)
BDS_COMMON=(-isysroot "$BDS_SDK" -miphoneos-version-min=15.0 -fobjc-arc -fblocks -Werror=return-type -Werror=implicit-function-declaration)
BDS_FRAMEWORKS=(-framework Foundation -framework UIKit -framework CoreGraphics -framework AdSupport -framework CoreTelephony -framework Security -framework WebKit -framework SystemConfiguration -framework CoreLocation -framework Contacts -framework EventKit -framework Photos -framework AVFoundation -framework CoreMedia -framework QuartzCore -framework CoreMotion)
mkdir -p build-ui1 dist-ui1
xcrun --sdk macosx clang -fobjc-arc -fblocks -framework Foundation tests/LaunchStateTests.m -o build-ui1/LaunchStateTests
build-ui1/LaunchStateTests
for BDS_ARCH in arm64 arm64e; do
    xcrun --sdk iphoneos clang -arch "$BDS_ARCH" "${BDS_COMMON[@]}" "${BDS_FRAMEWORKS[@]}" -Wl,-no_fixup_chains -dynamiclib -install_name @rpath/BDSpoofer_1.8.1_UI1.3_12.20.08.dylib BDSpoofer.m -o "build-ui1/BDSpoofer_$BDS_ARCH.dylib"
    xcrun --sdk iphoneos clang -arch "$BDS_ARCH" "${BDS_COMMON[@]}" -DBDS_MANAGER_BUILD=1 -Wl,-no_fixup_chains -framework Foundation -framework UIKit -framework CoreGraphics CraneManager/BDSCraneManager.m -o "build-ui1/BDSCraneManager_$BDS_ARCH"
done
lipo -create build-ui1/BDSpoofer_arm64.dylib build-ui1/BDSpoofer_arm64e.dylib -output dist-ui1/BDSpoofer_1.8.1_UI1.3_12.20.08.dylib
codesign --force --sign - --timestamp=none dist-ui1/BDSpoofer_1.8.1_UI1.3_12.20.08.dylib
for BDS_ARCH in arm64 arm64e; do
    xcrun --sdk iphoneos clang -arch "$BDS_ARCH" "${BDS_COMMON[@]}" \
        -framework Foundation -framework UIKit \
        -dynamiclib -install_name @rpath/WakeOpen.dylib \
        WakeOpen/WakeOpen.m -o "build-ui1/WakeOpen_$BDS_ARCH.dylib"
done
lipo -create build-ui1/WakeOpen_arm64.dylib build-ui1/WakeOpen_arm64e.dylib -output build-ui1/WakeOpen.dylib
codesign --force --sign - --timestamp=none build-ui1/WakeOpen.dylib
BDS_APP=build-ui1/package/Applications/BDSCraneManager.app
rm -rf build-ui1/package
mkdir -p "$BDS_APP" build-ui1/package/Library/libSandy build-ui1/package/Library/LaunchDaemons build-ui1/package/var/jb/Library/MobileSubstrate/DynamicLibraries build-ui1/package/usr/libexec build-ui1/package/DEBIAN build-ui1/deb
xcrun --sdk iphoneos clang -arch arm64 "${BDS_COMMON[@]}" -Wl,-no_fixup_chains -framework Foundation CraneManager/BDSLaunchDaemon.m -o build-ui1/BDSLaunchDaemon
cp build-ui1/BDSLaunchDaemon build-ui1/package/usr/libexec/BDSLaunchDaemon
cp CraneManager/com.codex.bdspoofer.launch.plist build-ui1/package/Library/LaunchDaemons/com.codex.bdspoofer.launch.plist
chmod 0755 build-ui1/package/usr/libexec/BDSLaunchDaemon
codesign --force --sign - --timestamp=none --entitlements CraneManager/BDSLaunchDaemon.entitlements build-ui1/package/usr/libexec/BDSLaunchDaemon
cp build-ui1/WakeOpen.dylib build-ui1/package/var/jb/Library/MobileSubstrate/DynamicLibraries/WakeOpen.dylib
cp WakeOpen/WakeOpen.plist build-ui1/package/var/jb/Library/MobileSubstrate/DynamicLibraries/WakeOpen.plist
codesign --force --sign - --timestamp=none build-ui1/package/var/jb/Library/MobileSubstrate/DynamicLibraries/WakeOpen.dylib
cp build-ui1/BDSCraneManager_arm64 "$BDS_APP/BDSCraneManager"
cp CraneManager/Info.plist bdspoofer_config.plist CraneManager/AppIcon60x60@2x.png CraneManager/AppIcon60x60@3x.png "$BDS_APP/"
cp CraneManager/BDSCraneManager.libSandy.plist build-ui1/package/Library/libSandy/BDSCraneManager.plist
cp CraneManager/control CraneManager/postinst CraneManager/prerm build-ui1/package/DEBIAN/
chmod 0755 "$BDS_APP/BDSCraneManager" build-ui1/package/DEBIAN/postinst build-ui1/package/DEBIAN/prerm
codesign --force --sign - --timestamp=none --entitlements CraneManager/BDSCraneManager.entitlements "$BDS_APP"
printf '2.0\n' > build-ui1/deb/debian-binary
COPYFILE_DISABLE=1 tar -C build-ui1/package/DEBIAN -czf build-ui1/deb/control.tar.gz .
COPYFILE_DISABLE=1 tar -C build-ui1/package --exclude='./DEBIAN' -czf build-ui1/deb/data.tar.gz .
python3 scripts/make_deb_ar.py dist-ui1/BDSpooferCraneManager_1.0.3-ui1_12.20.08_RootHide.deb build-ui1/deb/debian-binary build-ui1/deb/control.tar.gz build-ui1/deb/data.tar.gz
codesign --verify --strict dist-ui1/BDSpoofer_1.8.1_UI1.3_12.20.08.dylib
codesign --verify --strict "$BDS_APP"
codesign --verify --strict build-ui1/package/var/jb/Library/MobileSubstrate/DynamicLibraries/WakeOpen.dylib
lipo -info dist-ui1/BDSpoofer_1.8.1_UI1.3_12.20.08.dylib
lipo -info "$BDS_APP/BDSCraneManager"
lipo -info build-ui1/package/var/jb/Library/MobileSubstrate/DynamicLibraries/WakeOpen.dylib
otool -hv dist-ui1/BDSpoofer_1.8.1_UI1.3_12.20.08.dylib
otool -L dist-ui1/BDSpoofer_1.8.1_UI1.3_12.20.08.dylib
python3 -c 'import sys; b=open(sys.argv[1],"rb").read(); assert b.startswith(b"!<arch>\n") and b"debian-binary" in b and len(b)>10000, len(b)' dist-ui1/BDSpooferCraneManager_1.0.3-ui1_12.20.08_RootHide.deb
tar -tzf build-ui1/deb/data.tar.gz
cp RELEASE_UI1.md bdspoofer_config.plist dist-ui1/
cp dist-ui1/BDSpoofer_1.8.1_UI1.3_12.20.08.dylib "dist-ui1/鍗愯В_1.8.1_UI1.3_12.20.08.dylib"
cp dist-ui1/BDSpooferCraneManager_1.0.3-ui1_12.20.08_RootHide.deb "dist-ui1/鍗嶈В_1.0.2_UI1.3_10.17.09_RootHide.deb"
# 浜や粯鍛藉悕锛歁 = 鎻掍欢 dylib锛孹 = 绠＄悊鍣?deb锛岀増鏈彿閫掑
cp dist-ui1/BDSpoofer_1.8.1_UI1.3_12.20.08.dylib "dist-ui1/M-12.20.08.dylib"
cp dist-ui1/BDSpooferCraneManager_1.0.3-ui1_12.20.08_RootHide.deb "dist-ui1/X-12.20.08.deb"
(cd dist-ui1 && shasum -a 256 M-12.20.08.dylib X-12.20.08.deb BDSpoofer_1.8.1_UI1.3_12.20.08.dylib BDSpooferCraneManager_1.0.3-ui1_12.20.08_RootHide.deb > SHA256SUMS.txt)

# L2TP看门：只注入 SpringBoard，不进极速。
GUARD_ROOT=build-ui1/l2tpguard
rm -rf "$GUARD_ROOT"
mkdir -p "$GUARD_ROOT/var/jb/Library/MobileSubstrate/DynamicLibraries" \
         "$GUARD_ROOT/var/jb/var/mobile/Library/Preferences" \
         "$GUARD_ROOT/DEBIAN" build-ui1/guarddeb
for BDS_ARCH in arm64 arm64e; do
    xcrun --sdk iphoneos clang -arch "$BDS_ARCH" "${BDS_COMMON[@]}" \
        -framework Foundation -framework UIKit \
        -dynamiclib -install_name @rpath/L2TPGuard.dylib \
        L2TPGuard/L2TPGuard.m -o "build-ui1/L2TPGuard_$BDS_ARCH.dylib"
done
lipo -create build-ui1/L2TPGuard_arm64.dylib build-ui1/L2TPGuard_arm64e.dylib \
    -output "$GUARD_ROOT/var/jb/Library/MobileSubstrate/DynamicLibraries/L2TPGuard.dylib"
cp L2TPGuard/L2TPGuard.plist "$GUARD_ROOT/var/jb/Library/MobileSubstrate/DynamicLibraries/L2TPGuard.plist"
cp L2TPGuard/com.bds.l2tpguard.plist "$GUARD_ROOT/var/jb/var/mobile/Library/Preferences/com.bds.l2tpguard.plist"
cp L2TPGuard/control L2TPGuard/postinst "$GUARD_ROOT/DEBIAN/"
chmod 0755 "$GUARD_ROOT/DEBIAN/postinst"
codesign --force --sign - --timestamp=none "$GUARD_ROOT/var/jb/Library/MobileSubstrate/DynamicLibraries/L2TPGuard.dylib"
printf '2.0\n' > build-ui1/guarddeb/debian-binary
COPYFILE_DISABLE=1 tar -C "$GUARD_ROOT/DEBIAN" -czf build-ui1/guarddeb/control.tar.gz .
COPYFILE_DISABLE=1 tar -C "$GUARD_ROOT" --exclude='./DEBIAN' -czf build-ui1/guarddeb/data.tar.gz .
python3 scripts/make_deb_ar.py dist-ui1/L2TPGuard_10.17.09_RootHide.deb build-ui1/guarddeb/debian-binary build-ui1/guarddeb/control.tar.gz build-ui1/guarddeb/data.tar.gz
(cd dist-ui1 && shasum -a 256 L2TPGuard_10.17.09_RootHide.deb >> SHA256SUMS.txt)

# 亮屏打开：已合入管理器安装包，同时保留单独 deb 作为兼容产物。
WAKE_ROOT=build-ui1/wakeopen
rm -rf "$WAKE_ROOT"
mkdir -p "$WAKE_ROOT/var/jb/Library/MobileSubstrate/DynamicLibraries" \
         "$WAKE_ROOT/DEBIAN" build-ui1/wakedeb
cp build-ui1/WakeOpen.dylib \
    "$WAKE_ROOT/var/jb/Library/MobileSubstrate/DynamicLibraries/WakeOpen.dylib"
cp WakeOpen/WakeOpen.plist "$WAKE_ROOT/var/jb/Library/MobileSubstrate/DynamicLibraries/WakeOpen.plist"
cp WakeOpen/control WakeOpen/postinst "$WAKE_ROOT/DEBIAN/"
chmod 0755 "$WAKE_ROOT/DEBIAN/postinst"
codesign --force --sign - --timestamp=none "$WAKE_ROOT/var/jb/Library/MobileSubstrate/DynamicLibraries/WakeOpen.dylib"
printf '2.0\n' > build-ui1/wakedeb/debian-binary
COPYFILE_DISABLE=1 tar -C "$WAKE_ROOT/DEBIAN" -czf build-ui1/wakedeb/control.tar.gz .
COPYFILE_DISABLE=1 tar -C "$WAKE_ROOT" --exclude='./DEBIAN' -czf build-ui1/wakedeb/data.tar.gz .
python3 scripts/make_deb_ar.py dist-ui1/BDSWakeOpen_12.20.08_RootHide.deb build-ui1/wakedeb/debian-binary build-ui1/wakedeb/control.tar.gz build-ui1/wakedeb/data.tar.gz
(cd dist-ui1 && shasum -a 256 BDSWakeOpen_12.20.08_RootHide.deb >> SHA256SUMS.txt)

# AppData 置顶：只注入 SpringBoard，把长按菜单里的 AppData 放回第一项。
TOP_ROOT=build-ui1/appdatatop
rm -rf "$TOP_ROOT"
mkdir -p "$TOP_ROOT/var/jb/Library/MobileSubstrate/DynamicLibraries" \
         "$TOP_ROOT/DEBIAN" build-ui1/topdeb
for BDS_ARCH in arm64 arm64e; do
    xcrun --sdk iphoneos clang -arch "$BDS_ARCH" "${BDS_COMMON[@]}" \
        -framework Foundation \
        -dynamiclib -install_name @rpath/AppDataTop.dylib \
        AppDataTop/AppDataTop.m -o "build-ui1/AppDataTop_$BDS_ARCH.dylib"
done
lipo -create build-ui1/AppDataTop_arm64.dylib build-ui1/AppDataTop_arm64e.dylib \
    -output "$TOP_ROOT/var/jb/Library/MobileSubstrate/DynamicLibraries/AppDataTop.dylib"
cp AppDataTop/AppDataTop.plist "$TOP_ROOT/var/jb/Library/MobileSubstrate/DynamicLibraries/AppDataTop.plist"
cp AppDataTop/control AppDataTop/postinst "$TOP_ROOT/DEBIAN/"
chmod 0755 "$TOP_ROOT/DEBIAN/postinst"
codesign --force --sign - --timestamp=none "$TOP_ROOT/var/jb/Library/MobileSubstrate/DynamicLibraries/AppDataTop.dylib"
printf '2.0\n' > build-ui1/topdeb/debian-binary
COPYFILE_DISABLE=1 tar -C "$TOP_ROOT/DEBIAN" -czf build-ui1/topdeb/control.tar.gz .
COPYFILE_DISABLE=1 tar -C "$TOP_ROOT" --exclude='./DEBIAN' -czf build-ui1/topdeb/data.tar.gz .
python3 scripts/make_deb_ar.py dist-ui1/AppDataTop_1.0.2_RootHide.deb build-ui1/topdeb/debian-binary build-ui1/topdeb/control.tar.gz build-ui1/topdeb/data.tar.gz
(cd dist-ui1 && shasum -a 256 AppDataTop_1.0.2_RootHide.deb >> SHA256SUMS.txt)

# ── 快手检测探针（只读，不修改 App 逻辑）──
for BDS_ARCH in arm64 arm64e; do
    xcrun --sdk iphoneos clang -arch "$BDS_ARCH" "${BDS_COMMON[@]}" \
        -framework Foundation -framework UIKit -framework CoreGraphics \
        -dynamiclib -install_name @rpath/KSProbe.dylib \
        KSProbe/KSProbe.m -o "build-ui1/KSProbe_$BDS_ARCH.dylib"
done
lipo -create build-ui1/KSProbe_arm64.dylib build-ui1/KSProbe_arm64e.dylib \
    -output "dist-ui1/KSProbe.dylib"
codesign --force --sign - --timestamp=none "dist-ui1/KSProbe.dylib"
codesign --verify --strict "dist-ui1/KSProbe.dylib"
lipo -info "dist-ui1/KSProbe.dylib"

# ── 快手设备信息伪装插件（KSSpoofer）──
for BDS_ARCH in arm64 arm64e; do
    xcrun --sdk iphoneos clang -arch "$BDS_ARCH" "${BDS_COMMON[@]}"         -framework Foundation -framework UIKit -framework CoreGraphics -framework Security -framework AdSupport         -dynamiclib -install_name @rpath/KSSpoofer.dylib         KSSpoofer/KSSpoofer.m -o "build-ui1/KSSpoofer_$BDS_ARCH.dylib"
done
lipo -create build-ui1/KSSpoofer_arm64.dylib build-ui1/KSSpoofer_arm64e.dylib     -output "dist-ui1/KSSpoofer.dylib"
codesign --force --sign - --timestamp=none "dist-ui1/KSSpoofer.dylib"
codesign --verify --strict "dist-ui1/KSSpoofer.dylib"
lipo -info "dist-ui1/KSSpoofer.dylib"

# ── 快手伪装 deb（和极速一样的安装方式）──
KSDEB_ROOT=build-ui1/ksspooferdeb_root
KSDEB_OUT=build-ui1/ksspooferdeb
rm -rf "$KSDEB_ROOT" "$KSDEB_OUT"
mkdir -p "$KSDEB_ROOT/var/jb/Library/MobileSubstrate/DynamicLibraries" "$KSDEB_ROOT/DEBIAN" "$KSDEB_OUT"
cp dist-ui1/KSSpoofer.dylib "$KSDEB_ROOT/var/jb/Library/MobileSubstrate/DynamicLibraries/KSSpoofer.dylib"
cp KSSpoofer/KSSpoofer.plist "$KSDEB_ROOT/var/jb/Library/MobileSubstrate/DynamicLibraries/KSSpoofer.plist"
cp KSSpoofer/control KSSpoofer/postinst "$KSDEB_ROOT/DEBIAN/"
chmod 0755 "$KSDEB_ROOT/DEBIAN/postinst"
codesign --force --sign - --timestamp=none "$KSDEB_ROOT/var/jb/Library/MobileSubstrate/DynamicLibraries/KSSpoofer.dylib"
printf '2.0\n' > "$KSDEB_OUT/debian-binary"
COPYFILE_DISABLE=1 tar -C "$KSDEB_ROOT/DEBIAN" -czf "$KSDEB_OUT/control.tar.gz" .
COPYFILE_DISABLE=1 tar -C "$KSDEB_ROOT" --exclude='./DEBIAN' -czf "$KSDEB_OUT/data.tar.gz" .
python3 scripts/make_deb_ar.py dist-ui1/KSSpoofer_10.18.06_RootHide.deb "$KSDEB_OUT/debian-binary" "$KSDEB_OUT/control.tar.gz" "$KSDEB_OUT/data.tar.gz"
(cd dist-ui1 && shasum -a 256 KSSpoofer_10.18.06_RootHide.deb >> SHA256SUMS.txt)

# ── 快手伪装管理器 App（独立图标，先随机再启动快手）──
KSMGR_ROOT=build-ui1/ksmanager
KSMGR_APP="$KSMGR_ROOT/Applications/KSSpooferManager.app"
rm -rf "$KSMGR_ROOT"
mkdir -p "$KSMGR_APP" "$KSMGR_ROOT/DEBIAN" build-ui1/ksmgrdeb
for BDS_ARCH in arm64 arm64e; do
    xcrun --sdk iphoneos clang -arch "$BDS_ARCH" "${BDS_COMMON[@]}" \
        -framework Foundation -framework UIKit -framework CoreGraphics \
        KSSpooferManager/main.m -o "build-ui1/KSSpooferManager_$BDS_ARCH"
done
lipo -create build-ui1/KSSpooferManager_arm64 build-ui1/KSSpooferManager_arm64e \
    -output "$KSMGR_APP/KSSpooferManager"
cp KSSpooferManager/Info.plist KSSpooferManager/AppIcon60x60@2x.png KSSpooferManager/AppIcon60x60@3x.png "$KSMGR_APP/"
codesign --force --sign - --timestamp=none --entitlements KSSpooferManager/KSSpooferManager.entitlements "$KSMGR_APP"
cp KSSpoofer/control.kSMGR "$KSMGR_ROOT/DEBIAN/control"
cat > "$KSMGR_ROOT/DEBIAN/postinst" << 'KSPOST'
#!/bin/sh
set -e
ROOT_PREFIX="/var/jb"
if [ "$(dpkg --print-architecture 2>/dev/null)" = "iphoneos-arm" ]; then
    ROOT_PREFIX=""
fi
APP_PATH="$ROOT_PREFIX/Applications/KSSpooferManager.app"
if [ -d "$APP_PATH" ]; then
    chown -R root:wheel "$APP_PATH" 2>/dev/null || true
    chmod 0755 "$APP_PATH/KSSpooferManager" 2>/dev/null || true
fi
if command -v uicache >/dev/null 2>&1; then
    uicache -p "$APP_PATH" >/dev/null 2>&1 || uicache >/dev/null 2>&1 || true
fi
exit 0
KSPOST
cat > "$KSMGR_ROOT/DEBIAN/prerm" << 'KSPRE'
#!/bin/sh
if command -v uicache >/dev/null 2>&1; then
    uicache -u com.bds.ksspooffer.manager >/dev/null 2>&1 || true
fi
exit 0
KSPRE
chmod 0755 "$KSMGR_ROOT/DEBIAN/postinst" "$KSMGR_ROOT/DEBIAN/prerm"
printf '2.0\n' > build-ui1/ksmgrdeb/debian-binary
COPYFILE_DISABLE=1 tar -C "$KSMGR_ROOT/DEBIAN" -czf build-ui1/ksmgrdeb/control.tar.gz .
COPYFILE_DISABLE=1 tar -C "$KSMGR_ROOT" --exclude='./DEBIAN' -czf build-ui1/ksmgrdeb/data.tar.gz .
python3 scripts/make_deb_ar.py dist-ui1/KSSpooferManager_10.18.06.deb build-ui1/ksmgrdeb/debian-binary build-ui1/ksmgrdeb/control.tar.gz build-ui1/ksmgrdeb/data.tar.gz
(cd dist-ui1 && shasum -a 256 KSSpooferManager_10.18.06.deb >> SHA256SUMS.txt)

# ── 管理器 IPA（TrollStore 安装，一定有图标）──
KSIPA_ROOT=build-ui1/ksipa
rm -rf "$KSIPA_ROOT"
mkdir -p "$KSIPA_ROOT/Payload"
cp -R "$KSMGR_APP" "$KSIPA_ROOT/Payload/"
codesign --force --sign - --timestamp=none --entitlements KSSpooferManager/KSSpooferManager.entitlements "$KSIPA_ROOT/Payload/KSSpooferManager.app"
(cd "$KSIPA_ROOT" && zip -qry ../../dist-ui1/KSSpooferManager_10.18.06.ipa Payload)
