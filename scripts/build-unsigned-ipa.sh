#!/usr/bin/env bash
# 在 macOS 上本地构建未签名 IPA（与 .github/workflows/build-ipa.yml 等价）。
# 依赖：macOS + Xcode（需支持工程的最低部署版本，当前工程为 iOS 26.5）。
#
# 用法示例：
#   BUNDLE_ID=com.yourname.ninebotplus APP_GROUP=group.com.yourname.ninebotplus ./scripts/build-unsigned-ipa.sh
#   DEPLOYMENT_TARGET=26.0 ./scripts/build-unsigned-ipa.sh
# 产物：dist/NineBotPlus-unsigned.ipa
set -euo pipefail

cd "$(dirname "$0")/.."

BUNDLE_ID="${BUNDLE_ID:-com.example.NineBotPlus}"
APP_GROUP="${APP_GROUP:-group.com.example.NineBotPlus}"
DEPLOYMENT_TARGET="${DEPLOYMENT_TARGET:-}"

if [ "$(uname -s)" != "Darwin" ]; then
  echo "只能在 macOS 上运行（需要 Xcode 的 iOS SDK）。" >&2
  exit 1
fi
command -v xcodebuild >/dev/null || { echo "未找到 xcodebuild，请先安装 Xcode。" >&2; exit 1; }

echo "== Xcode =="
xcodebuild -version

echo "== 替换占位 Bundle ID / App Group =="
BUNDLE_ID="$BUNDLE_ID" APP_GROUP="$APP_GROUP" python3 - <<'PY'
import os
import pathlib

root = pathlib.Path("mini-ninebot")
bundle = os.environ["BUNDLE_ID"].strip()
group = os.environ["APP_GROUP"].strip()
if not bundle or not group:
    raise SystemExit("bundle_id 与 app_group 不能为空")
if not group.startswith("group."):
    raise SystemExit("app_group 必须以 group. 开头")

old_bundle = "com.example.NineBotPlus"
old_group = "group.com.example.NineBotPlus"
exts = {".pbxproj", ".entitlements", ".plist", ".swift", ".xcconfig"}
changed = []
for path in sorted(root.rglob("*")):
    if not path.is_file() or path.suffix not in exts:
        continue
    original = path.read_text(encoding="utf-8")
    patched = original.replace(old_group, "@@NINEBOT_APP_GROUP@@")
    patched = patched.replace(old_bundle, "@@NINEBOT_BUNDLE_ID@@")
    patched = patched.replace("@@NINEBOT_APP_GROUP@@", group)
    patched = patched.replace("@@NINEBOT_BUNDLE_ID@@", bundle)
    if patched != original:
        path.write_text(patched, encoding="utf-8")
        changed.append(str(path))
for item in changed:
    print("  patched " + item)
print(f"共修改 {len(changed)} 个文件")
PY

echo "== 构建（未签名）=="
args=(
  -project mini-ninebot/mini-ninebot.xcodeproj
  -target mini-ninebot
  -configuration Release
  -sdk iphoneos
  -derivedDataPath build
  CODE_SIGNING_ALLOWED=NO
  CODE_SIGNING_REQUIRED=NO
  CODE_SIGN_IDENTITY=""
)
if [ -n "$DEPLOYMENT_TARGET" ]; then
  args+=("IPHONEOS_DEPLOYMENT_TARGET=$DEPLOYMENT_TARGET")
fi
xcodebuild "${args[@]}" build

APP="$(find build/Build/Products/Release-iphoneos -maxdepth 1 -name 'mini-ninebot.app' | head -1)"
if [ -z "$APP" ]; then
  echo "未找到 mini-ninebot.app" >&2
  exit 1
fi
echo "== 打包 IPA =="
rm -rf dist
mkdir -p dist/Payload
cp -R "$APP" dist/Payload/
(cd dist && zip -qry NineBotPlus-unsigned.ipa Payload)
shasum -a 256 dist/NineBotPlus-unsigned.ipa
echo "完成：dist/NineBotPlus-unsigned.ipa"
