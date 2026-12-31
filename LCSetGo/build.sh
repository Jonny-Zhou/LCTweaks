#!/usr/bin/env bash
# LCSetGo 1.27.0 local build — Set recipe: Swift 6.4.2,
# community iPhoneOS 27.2 SDK, custom tbds,
# os_version_check.c, NO dynamic_lookup.
# UTType symbols bind via libswiftUniformTypeIdentifiers
# (already a 1.26.0 dependency); no extra framework dep.
# StikJIT payload embedded via src/payload.S (.incbin
# from work/payload, extracted ZCJIT.framework.zip
# 1.0.2; zip sha256 verified below before building).
set -euo pipefail
ROOT=$HOME/workspace/projects/lcsetgo-1.27.0
BUNDLE="$HOME/.swiftpm/swift-sdks/darwin.artifactbundle"
SDK="$BUNDLE/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS27.2.sdk"
SWIFT_RES="$BUNDLE/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift"
SWIFTC="$HOME/swift/swift-6.4.2-RELEASE-ubuntu24.04/usr/bin/swiftc"
CLANG=/usr/lib/llvm-23/bin/clang
LD=/usr/bin/ld64.lld-23
export TMPDIR="$HOME/workspace/toolchains/tmp"
OUT="${OUT:-$HOME/workspace/your_files/LCSetGo.dylib}"
mkdir -p "$ROOT/build/cache" "$TMPDIR" "$(dirname "$OUT")"

echo "aa47b95546e57986455fc592ffff5fd1394ce53f38b2d63f94c7c50b5ebd24ca  $HOME/workspace/projects/LCTweaks/ZCJIT/ZCJIT.framework.zip" \
  | sha256sum -c -

cp "$HOME/workspace/projects/lcsetgo-1.27.0-source.swift" "$ROOT/src/LCSetGo.swift"

"$SWIFTC" -target arm64-apple-ios16.0 -sdk "$SDK" \
  -resource-dir "$SWIFT_RES" \
  -module-cache-path "$ROOT/build/cache/swift-modules" \
  -swift-version 5 -O -wmo -parse-as-library -emit-object \
  -Xfrontend -enable-cross-import-overlays \
  -module-name LCSetGo \
  -Xcc -fmodule-map-file="$SWIFT_RES/shims/module.modulemap" \
  -I "$SWIFT_RES/shims" \
  -o "$ROOT/build/swift.o" \
  "$ROOT/src/LCSetGo.swift"

"$CLANG" -target arm64-apple-ios16.0 -isysroot "$SDK" \
  -fobjc-arc -O2 \
  -c "$ROOT/src/LCSetGoConstructor.m" \
  -o "$ROOT/build/constructor.o"
"$CLANG" -target arm64-apple-ios16.0 -isysroot "$SDK" \
  -fobjc-arc -O2 \
  -c "$ROOT/src/LCSetGoStikJITHelpers.m" \
  -o "$ROOT/build/stikjit-helpers.o"
"$CLANG" -target arm64-apple-ios16.0 -isysroot "$SDK" \
  -O2 -fno-builtin \
  -c "$ROOT/src/os_version_check.c" \
  -o "$ROOT/build/os_version_check.o"
(cd "$ROOT/work/payload" && "$CLANG" \
  -target arm64-apple-ios16.0 -isysroot "$SDK" \
  -c "$ROOT/src/payload.S" -o "$ROOT/build/payload.o")

"$SWIFTC" -target arm64-apple-ios16.0 -sdk "$SDK" \
  -resource-dir "$SWIFT_RES" \
  -emit-library -module-name LCSetGo \
  -Xlinker "$ROOT/tbds/libswiftUIKit.tbd" \
  -Xlinker "$ROOT/tbds/UIKit-corner.tbd" \
  -framework UIKit -framework Foundation -framework Combine \
  "-ld-path=$LD" -Xclang-linker -mlinker-version=1200 \
  -Xlinker -platform_version -Xlinker ios \
  -Xlinker 16.0 -Xlinker 27.2 \
  -Xlinker -install_name -Xlinker @rpath/LCSetGo.dylib \
  -o "$OUT" \
  "$ROOT/build/swift.o" "$ROOT/build/constructor.o" \
  "$ROOT/build/stikjit-helpers.o" \
  "$ROOT/build/os_version_check.o" "$ROOT/build/payload.o"

/usr/lib/llvm-23/bin/llvm-strip -x "$OUT"
ls -l "$OUT"; sha256sum "$OUT"
