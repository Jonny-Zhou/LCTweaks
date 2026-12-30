#!/usr/bin/env bash
# LCSetGo LiveContainer AddOn dylib build (Linux + Swift + Darwin SDK).
# Same toolchain route as SourceBox AddOn.
set -euo pipefail
ROOT="${LCSETGO_ROOT:-$HOME/workspace/lcsetgo}"
# 1.24.2: build-support/ (os_version_check.c + custom tbds) is
# required for local builds; see header note in LCSetGo.swift.
# Community SDK libswiftUIKit.tbd is an empty reexport shell and
# the old availability stub misreported the OS version, which
# crashed 1.24.0 on device. Do not add -undefined dynamic_lookup.
WORK="$ROOT/build"
MIN_IOS="16.0"
RECORDED_SDK="27.2"

SWIFT_BIN="${SWIFT_BIN:-$HOME/workspace/toolchains/swift-6.4.3-RELEASE-ubuntu24.04/usr/bin}"
export PATH="$SWIFT_BIN:/usr/lib/llvm-23/bin:$PATH"
export LC_ALL=en_US.UTF-8
SDK_BUNDLE="$HOME/.swiftpm/swift-sdks/darwin.artifactbundle"
SDK="$(find "$SDK_BUNDLE/Developer/Platforms/iPhoneOS.platform/Developer/SDKs" -maxdepth 1 -name 'iPhoneOS[0-9]*.sdk' | sort -V | tail -n 1)"
TOOLCHAIN_LIB="$SDK_BUNDLE/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib"
LD="${LD64_LLD:-$SDK_BUNDLE/toolset/bin/orig/ld64.lld}"
CLANG_RT="$(ls "$TOOLCHAIN_LIB"/clang/*/lib/darwin/libclang_rt.ios.a | sort -V | tail -n 1)"
SWIFT_RES="$TOOLCHAIN_LIB/swift"
MACROS="$SDK_BUNDLE/OpenAppleMacrosServer"
PLUGINS="$(dirname "$(readlink -f "$(command -v swiftc)")")/../lib/swift/host/plugins"

echo "SDK: $SDK"
rm -rf "$WORK"
mkdir -p "$WORK/cache"

echo "== clang constructor =="
clang -target "arm64-apple-ios$MIN_IOS" -isysroot "$SDK" -fobjc-arc -O2 \
  -c "$ROOT/src/LCSetGoConstructor.m" -o "$WORK/LCSetGoConstructor.o"

echo "== clang os_version_check =="
clang -target "arm64-apple-ios$MIN_IOS" -isysroot "$SDK" -O2 -fno-builtin \
  -c "$ROOT/build-support/os_version_check.c" -o "$WORK/os_version_check.o"

echo "== swiftc dylib =="
swiftc -target "arm64-apple-ios$MIN_IOS" -sdk "$SDK" -resource-dir "$SWIFT_RES" \
  -module-cache-path "$WORK/cache/swift-modules" -swift-version 5 -O -wmo \
  -parse-as-library -emit-library \
  -Xfrontend -enable-cross-import-overlays \
  -load-plugin-executable "$MACROS#SwiftUIMacros" \
  -load-plugin-library "$PLUGINS/libObservationMacros.so" \
  -load-plugin-executable "$MACROS#AppIntentsMacros" \
  -module-name LCSetGo \
  "-ld-path=$LD" -Xclang-linker -mlinker-version=1200 \
  -Xlinker -platform_version -Xlinker ios -Xlinker "$MIN_IOS" -Xlinker "$RECORDED_SDK" \
  -Xlinker "$ROOT/build-support/libswiftUIKit.tbd" \
  -Xlinker "$ROOT/build-support/UIKit-corner.tbd" \
  -Xlinker -install_name -Xlinker @rpath/LCSetGo.dylib \
  -o "$ROOT/LCSetGo.dylib" \
  "$ROOT/src/LCSetGo.swift" "$WORK/LCSetGoConstructor.o" "$WORK/os_version_check.o"

/usr/lib/llvm-23/bin/llvm-strip -x "$ROOT/LCSetGo.dylib"
file "$ROOT/LCSetGo.dylib"
ls -lh "$ROOT/LCSetGo.dylib"
shasum -a 256 "$ROOT/LCSetGo.dylib"
echo DONE
