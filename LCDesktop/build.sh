#!/bin/bash
# LCDesktop 构建：单文件 Objective-C → arm64 dylib（Linux 交叉编译，套用 LC 构建管线工具链）
set -euo pipefail
cd "$(dirname "$0")"

SDK_BUNDLE="${LC_SDK_BUNDLE:-$HOME/.swiftpm/swift-sdks/darwin.artifactbundle}"
SDK="$(find "$SDK_BUNDLE/Developer/Platforms/iPhoneOS.platform/Developer/SDKs" -maxdepth 1 -name 'iPhoneOS[0-9]*.sdk' 2>/dev/null | sort -V | tail -n 1)"
[[ -n "$SDK" && -f "$SDK/SDKSettings.json" ]] || { echo "error: no iPhoneOS SDK in $SDK_BUNDLE" >&2; exit 1; }
LD="$SDK_BUNDLE/toolset/bin/orig/ld64.lld"
SDK_VER="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["Version"])' "$SDK/SDKSettings.json")"
MIN_IOS="${MIN_IOS:-15.0}"

clang -target "arm64-apple-ios$MIN_IOS" -isysroot "$SDK" "--ld-path=$LD" -mlinker-version=1200 \
  -Xlinker -platform_version -Xlinker ios -Xlinker "$MIN_IOS" -Xlinker "$SDK_VER" \
  -Xlinker -x -Xlinker -S -Xlinker -dead_strip \
  -Os -g0 -fobjc-arc \
  -dynamiclib -install_name "@rpath/LCDesktop.dylib" \
  -framework Foundation -framework UIKit -framework CoreGraphics -framework QuartzCore -framework AVFoundation -framework PhotosUI -framework Security \
  LCDesktop.m -o LCDesktop.dylib

file LCDesktop.dylib
shasum -a 256 LCDesktop.dylib
ls -l LCDesktop.dylib

# 版本一致性守卫：内嵌 LCDVersion 必须与 version.json 一致，且 dylib 内含该版本字符串。
EMBEDDED="$(sed -n 's/.*LCDVersion = @"\([0-9.]*\)".*/\1/p' LCDesktop.m | head -n 1)"
JSONVER="$(python3 -c 'import json; print(json.load(open("version.json"))["version"])')"
[[ -n "$EMBEDDED" && "$EMBEDDED" == "$JSONVER" ]] || { echo "error: LCDVersion ($EMBEDDED) != version.json ($JSONVER)" >&2; exit 1; }
grep -aq "$EMBEDDED" LCDesktop.dylib || { echo "error: dylib missing embedded version $EMBEDDED" >&2; exit 1; }
echo "version guard OK: $EMBEDDED"

# 回填 version.json 的 size/sha256（与产物对齐）
python3 - <<'EOF'
import json, hashlib
data = open("LCDesktop.dylib","rb").read()
v = json.load(open("version.json"))
v["size"] = len(data)
v["sha256"] = hashlib.sha256(data).hexdigest()
json.dump(v, open("version.json","w"), ensure_ascii=False, indent=2)
print("version.json updated:", v["version"], v["size"], v["sha256"][:16])
EOF
