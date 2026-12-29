#!/usr/bin/env bash
# ==============================================================
# 去除系统应用签名校验（services.jar）
# 方法来源：flasHH Chaton 文档《系统应用签名验证 → 去除验证》
#   （转载自白羊唐黎明）：反编译 services.jar，搜索
#   getMinimumSignatureSchemeVersionForTargetSdk，
#   把 invoke-static + move-result 两行替换成 const/4 v0, 0x0。
# 流程：baksmali 反编译所有 classes*.dex → 替换 → smali 回编译 → 重打包 jar
#       → 删除 framework/oat/arm64/services.*（开机自动重新 dex2oat）
# 用法： bash apk_patch/patch_services_sigverify.sh <images 目录>
# 依赖： java（default-jre-headless）；工具 jar 首次自动下载到 apk_patch/tools/
# ==============================================================
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IMAGES="${1:?用法: patch_services_sigverify.sh <images 目录>}"
TOOLS="$ROOT/apk_patch/tools"
mkdir -p "$TOOLS"

BAK="$TOOLS/baksmali-3.0.10-fat-release.jar"
SMA="$TOOLS/smali-3.0.10-fat-release.jar"
BAK_URL="https://github.com/baksmali/smali/releases/download/3.0.10/baksmali-3.0.10-fat-release.jar"
SMA_URL="https://github.com/baksmali/smali/releases/download/3.0.10/smali-3.0.10-fat-release.jar"

download() {
  local url="$1" out="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL -o "$out" "$url"
  elif command -v wget >/dev/null 2>&1; then
    wget -q -O "$out" "$url"
  else
    echo "[!] 需要 curl 或 wget 下载 smali 工具"; exit 1
  fi
}

command -v java >/dev/null 2>&1 || { echo "[!] 需要 java（apt-get install -y default-jre-headless）"; exit 1; }
[ -s "$BAK" ] || download "$BAK_URL" "$BAK"
[ -s "$SMA" ] || download "$SMA_URL" "$SMA"

JAR="$(find "$IMAGES" -type f -path '*framework/services.jar' 2>/dev/null | head -n1 || true)"
[ -n "$JAR" ] || { echo "[!] 未在 images 中找到 services.jar"; exit 1; }
echo "[+] services.jar: $JAR"

W="$ROOT/work_services"
rm -rf "$W"; mkdir -p "$W/dex_in" "$W/dex_out" "$W/smali"

python3 - "$JAR" "$W/dex_in" <<'PY'
import sys, zipfile, os
jar, out = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(jar) as z:
    for n in z.namelist():
        if n.startswith("classes") and n.endswith(".dex"):
            open(os.path.join(out, os.path.basename(n)), "wb").write(z.read(n))
            print("[+] extract", n)
PY

total=0
for dex in "$W"/dex_in/classes*.dex; do
  base="$(basename "$dex" .dex)"
  java -jar "$BAK" d "$dex" -o "$W/smali/$base" >/dev/null
  n="$(python3 "$ROOT/apk_patch/patch_smali_sigverify.py" "$W/smali/$base" | tail -n1)"
  total=$((total + n))
  if [ "$n" -gt 0 ]; then
    java -jar "$SMA" a "$W/smali/$base" -o "$W/dex_out/$base.dex" >/dev/null
  else
    cp -f "$dex" "$W/dex_out/$base.dex"
  fi
done

if [ "$total" -eq 0 ]; then
  echo "[!] 没有匹配到 getMinimumSignatureSchemeVersionForTargetSdk，services.jar 未修改"
  exit 1
fi
echo "[+] 已替换 $total 处（预期 4 处左右）"

python3 - "$JAR" "$W/dex_out" "$W/services.patched.jar" <<'PY'
import sys, zipfile, os
jar, dexout, out = sys.argv[1:4]
new = {n: open(os.path.join(dexout, n), "rb").read()
       for n in os.listdir(dexout) if n.endswith(".dex")}
with zipfile.ZipFile(jar) as zin, zipfile.ZipFile(out, "w") as zout:
    for item in zin.infolist():
        bn = os.path.basename(item.filename)
        if item.filename.startswith("classes") and item.filename.endswith(".dex") and bn in new:
            zout.writestr(item, new[bn])
        else:
            zout.writestr(item, zin.read(item.filename))
print("[+] repacked", out)
PY

cp -f "$W/services.patched.jar" "$JAR"

# 清掉 services 的旧 oat/art/vdex，让系统开机重新编译
find "$(dirname "$JAR")" -type f \( -name 'services.art' -o -name 'services.odex' -o -name 'services.vdex' \) -print -delete || true
echo "[+] 已去除系统应用签名校验补丁并清理旧 oat"
