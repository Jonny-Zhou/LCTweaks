#!/usr/bin/env bash
# DockGo LC UIAddOn dylib build (Linux + Swift + Darwin SDK).
set -euo pipefail
ADDON="$HOME/workspace/dockgo"
WORK="$ADDON/build"
MIN_IOS="16.0"
RECORDED_SDK="27.2"
export PATH="$HOME/workspace/toolchains/swift-6.4.3-RELEASE-ubuntu24.04/usr/bin:/usr/lib/llvm-23/bin:$PATH"
export LC_ALL=en_US.UTF-8
SDK_BUNDLE="$HOME/.swiftpm/swift-sdks/darwin.artifactbundle"
SDK="$(find "$SDK_BUNDLE/Developer/Platforms/iPhoneOS.platform/Developer/SDKs" -maxdepth 1 -name 'iPhoneOS[0-9]*.sdk' | sort -V | tail -n 1)"
TOOLCHAIN_LIB="$SDK_BUNDLE/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib"
LD="$SDK_BUNDLE/toolset/bin/orig/ld64.lld"
CLANG_RT="$(ls "$TOOLCHAIN_LIB"/clang/*/lib/darwin/libclang_rt.ios.a | sort -V | tail -n 1)"
SWIFT_RES="$TOOLCHAIN_LIB/swift"
echo "SDK: $SDK"
mkdir -p "$WORK/cache"
clang -target "arm64-apple-ios$MIN_IOS" -isysroot "$SDK" -fobjc-arc -O2 \
  -c "$ADDON/src/DockGoConstructor.m" -o "$WORK/DockGoConstructor.o"
swiftc -target "arm64-apple-ios$MIN_IOS" -sdk "$SDK" -resource-dir "$SWIFT_RES" \
  -module-cache-path "$WORK/cache/swift-modules" -swift-version 5 -O -wmo \
  -parse-as-library -emit-library \
  -Xfrontend -enable-cross-import-overlays \
  -module-name DockGo \
  "-ld-path=$LD" -Xclang-linker -mlinker-version=1200 \
  -Xlinker -platform_version -Xlinker ios -Xlinker "$MIN_IOS" -Xlinker "$RECORDED_SDK" \
  -Xlinker "$CLANG_RT" \
  -Xlinker -install_name -Xlinker @rpath/DockGo.dylib \
  -o "$ADDON/DockGo.dylib" \
  "$ADDON/src/DockGo.swift" "$WORK/DockGoConstructor.o"
/usr/lib/llvm-23/bin/llvm-strip -x "$ADDON/DockGo.dylib"
file "$ADDON/DockGo.dylib"
ls -lh "$ADDON/DockGo.dylib"
shasum -a 256 "$ADDON/DockGo.dylib"
echo DONE
