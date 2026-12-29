#!/usr/bin/env bash
# ==============================================================
# 静态修改系统 APK（不签名）：
#   apktool 解码 → patch.sh 修改 → apktool 回编译 → zipalign → 放回 images
# 修改后的系统 APK 不做签名；靠 apk_patch/patch_services_sigverify.sh 去除系统签名校验。
# 用法： bash apk_patch/patch_apks.sh <images 目录>
# 依赖： apktool zipalign
# ==============================================================
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IMAGES="${1:?用法: patch_apks.sh <images 目录>}"
PATCH_DIR="$ROOT/apk_patch/patches"
export PATH="$PATH:/usr/local/bin"

need_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "[!] 缺少 $1；请先安装: apt-get install -y apktool zipalign default-jre-headless"
    return 1
  }
}
need_cmd apktool || exit 1
need_cmd zipalign || exit 1

# 把系统 framework-res 注册给 apktool（解码资源时用）
FRAMEWORK_APK="$(find "$IMAGES" -maxdepth 6 -path '*framework/framework-res.apk' 2>/dev/null | head -n1)"
if [ -n "$FRAMEWORK_APK" ]; then
  apktool if "$FRAMEWORK_APK" >/dev/null 2>&1 || echo "[!] 注册 framework 失败（继续，可能影响资源解码）"
fi

ok=0; fail=0
for d in "$PATCH_DIR"/*/; do
  [ -d "$d" ] || continue
  [ -f "$d/disabled" ] && { echo "[=] $(basename "$d") 已禁用，跳过"; continue; }
  [ -f "$d/target.conf" ] || continue
  TARGET="$(grep -E '^target=' "$d/target.conf" | head -n1 | cut -d= -f2- | xargs)"
  [ -n "$TARGET" ] || { echo "[!] $(basename "$d") target.conf 缺少 target="; fail=$((fail+1)); continue; }
  APK="$IMAGES/$TARGET"
  if [ ! -f "$APK" ]; then
    echo "[!] $(basename "$d"): 目标不存在 $APK，跳过"
    fail=$((fail+1)); continue
  fi
  NAME="$(basename "$d")"
  W="$ROOT/work_apk/$NAME"
  rm -rf "$W"; mkdir -p "$W"
  echo "[+] $NAME -> $TARGET"

  if ! apktool d -f "$APK" -o "$W/dec" >"$W/decode.log" 2>&1; then
    echo "[!] $NAME 解码失败，看 $W/decode.log"; fail=$((fail+1)); continue
  fi
  if ! ( cd "$W/dec" && bash "$d/patch.sh" "$W/dec" "$ROOT" ); then
    echo "[!] $NAME patch.sh 失败"; fail=$((fail+1)); continue
  fi
  if ! apktool b "$W/dec" -o "$W/unsigned.apk" >"$W/build.log" 2>&1; then
    echo "[!] $NAME 回编译失败，看 $W/build.log"; fail=$((fail+1)); continue
  fi
  zipalign -f -p 4 "$W/unsigned.apk" "$W/aligned.apk"
  cp -f "$W/aligned.apk" "$APK"
  rm -rf "$(dirname "$APK")/oat"   # 清掉旧的 oat，首次开机由系统重新 dex2oat
  ok=$((ok+1))
done
echo "[=] APK 补丁完成：成功 $ok，失败/跳过 $fail（未签名）"
[ "$fail" -eq 0 ]
