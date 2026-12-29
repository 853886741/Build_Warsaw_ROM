# ==============================================================
# Build_Warsaw_ROM / make.sh
# 把小米官方完整卡刷包（warsaw 的 HyperOS）做成一个“官改”卡刷包：
#   payload -> 解包动态分区(erofs) -> 打补丁(属性/精简/特性/去AVB)
#   -> 重打包 erofs -> lpmake 重新生成 super.img -> 压缩 -> 打包
#
# 用法： bash make.sh <官方ROM的直链URL>
#   也可用环境变量：ROM_URL、TAG_SUFFIX、OS_VERSION
# ==============================================================
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
source "$ROOT/config.sh"

# 需要 root（挂载/权限/erofs 解包）
# 注意：部分 sudo 不支持 -E（preserving the entire environment is not supported），
# 所以这里显式把需要的环境变量传给 root 下的 make.sh。
if [ "$(id -u)" -ne 0 ]; then
  exec sudo env \
    ROM_URL="${ROM_URL:-}" \
    TAG_SUFFIX="${TAG_SUFFIX:-}" \
    OTA_DEVICE="${OTA_DEVICE:-}" \
    OTA_VERSION="${OTA_VERSION:-}" \
    OTA_WARNING="${OTA_WARNING:-}" \
    OS_VERSION="${OS_VERSION:-}" \
    bash "$ROOT/make.sh" "$@"
fi

ROM_URL="${ROM_URL:-${1:-}}"
[ -n "$ROM_URL" ] || { echo "用法: bash make.sh <官方ROM zip 直链>"; exit 1; }
TAG_SUFFIX="${TAG_SUFFIX:-}"
OTA_DEVICE="${OTA_DEVICE:-K90U}"
OTA_WARNING="${OTA_WARNING:-}"
OTA_VERSION="${OTA_VERSION:-}"

T_DIR="$ROOT/tools"
BUILD_ENV="$ROOT/build_env"
: > "$BUILD_ENV"
mkdir -p "$ROOT/work" "$ROOT/zip" "$ROOT/GithubRelease"

green() { echo -e "\033[1;32m[+] $*\033[0m"; }
yellow() { echo -e "\033[1;33m[!] $*\033[0m"; }
red() { echo -e "\033[1;31m[-] $*\033[0m"; }

# ---------------- 0. 工具检查 ----------------
for t in 7zzs payload_extract extract.erofs mkfs.erofs lpmake fspatch.py contextpatch.py; do
  if [ ! -f "$T_DIR/$t" ]; then
    yellow "缺少工具 $t，尝试执行 tools/fetch_tools.sh"
    bash "$ROOT/tools/fetch_tools.sh"
    break
  fi
done
chmod +x "$T_DIR"/7zzs "$T_DIR/payload_extract" "$T_DIR/extract.erofs" "$T_DIR/mkfs.erofs" "$T_DIR/lpmake" "$T_DIR/magiskboot" 2>/dev/null || true

WORK="$ROOT/work"
rm -rf "$WORK"/{vendor_zip,raw,images,super,zip,firmware}
mkdir -p "$WORK"/{vendor_zip,raw,images/config,super,zip,firmware/images}

# ---------------- 1. 下载官方包 ----------------
green "步骤 1/9 下载官方 ROM"
STOCK_ZIP="$WORK/stock.zip"
if [ ! -f "$STOCK_ZIP" ]; then
  aria2c --allow-overwrite=true -x16 -s16 -j"$(nproc)" -U "Mozilla/5.0" -o stock.zip -d "$WORK" "$ROM_URL" \
    || { yellow "aria2 失败，改用 wget"; wget -O "$STOCK_ZIP" "$ROM_URL"; }
fi

# ---------------- 2. 从 zip 中取出 payload.bin ----------------
green "步骤 2/9 取出 payload.bin"
"$T_DIR/7zzs" x -y -bso0 -bsp0 -o"$WORK/vendor_zip" "$STOCK_ZIP" payload.bin >/dev/null
PAYLOAD="$WORK/vendor_zip/payload.bin"
[ -f "$PAYLOAD" ] || { red "没找到 payload.bin（这可能是线刷包/带 recovery 的包，换 full OTA zip）"; exit 1; }

# ---------------- 3. payload 解包（全部镜像）----------------
green "步骤 3/9 payload 解包所有镜像"
"$T_DIR/payload_extract" -s -o "$WORK/raw" -i "$PAYLOAD" -x -T0
rm -f "$PAYLOAD"

# ---------------- 4. 分区归类 & erofs 解包 ----------------
green "步骤 4/9 解包动态分区（erofs）"
is_dynamic() {
  local n="$1"
  for p in "${DYNAMIC_PARTS[@]}"; do [ "$p" = "$n" ] && return 0; done
  return 1
}
for f in "$WORK"/raw/*.img; do
  base="$(basename "$f" .img)"
  if is_dynamic "$base"; then
    continue
  fi
  mv -f "$f" "$WORK/firmware/images/"
done

for p in "${DYNAMIC_PARTS[@]}"; do
  [ -f "$WORK/raw/$p.img" ] || { yellow "没有 $p.img，跳过"; continue; }
  ( cd "$WORK/images" && "$T_DIR/extract.erofs" -i "$WORK/raw/$p.img" -x -s )
  [ -d "$WORK/images/$p" ] || { red "解包 $p 失败"; exit 1; }
  rm -f "$WORK/raw/$p.img"
done
green "解包完成，未参与修改的镜像保留在 firmware/images"

# ---------------- 5. 官改补丁 ----------------
green "步骤 5/9 应用官改补丁"

# 5.1 files/common 覆盖（按 images 下的相对路径放文件即可，例如 files/common/mi_ext/etc/xxx）
if [ -d "$ROOT/files/common" ]; then
  cp -rf "$ROOT/files/common/." "$WORK/images/" 2>/dev/null || true
fi

# 5.2 追加 build.prop
MI_EXT_PROP="$WORK/images/mi_ext/etc/build.prop"
if [ -d "$WORK/images/mi_ext" ] && [ -f "$MI_EXT_PROP" ] && [ -f "$ROOT/files/mi_ext_build.prop" ]; then
  cat "$ROOT/files/mi_ext_build.prop" >> "$MI_EXT_PROP"
  green "已追加 mi_ext/etc/build.prop"
elif [ -d "$WORK/images/system_ext" ]; then
  SYS_PROP="$(find "$WORK/images/system" "$WORK/images/system_ext" -maxdepth 3 -name build.prop 2>/dev/null | head -n1 || true)"
  if [ -n "$SYS_PROP" ] && [ -f "$ROOT/files/mi_ext_build.prop" ]; then
    cat "$ROOT/files/mi_ext_build.prop" >> "$SYS_PROP"
    green "无 mi_ext 分区，已追加到 $SYS_PROP"
  fi
fi

# 5.3 精简应用（files/apps_remove.txt，一行一个 images 下的相对路径）
if [ -f "$ROOT/files/apps_remove.txt" ]; then
  while IFS= read -r rel || [ -n "$rel" ]; do
    rel="${rel%%#*}"; rel="$(echo "$rel" | xargs)"
    [ -z "$rel" ] && continue
    rm -rf "$WORK/images/$rel"
  done < "$ROOT/files/apps_remove.txt"
  green "已按 files/apps_remove.txt 精简"
fi

# 5.4 特性 XML 修改（warsaw.xml，按需删改）
DF_XML="$(find "$WORK/images/product/etc/device_features" -maxdepth 1 -name "$DEVICE_FEATURES_XML" 2>/dev/null | head -n1 || true)"
if [ -n "$DF_XML" ]; then
  sed -i 's|<bool name="support_aod_fullscreen">false</bool>|<bool name="support_aod_fullscreen">true</bool>|g' "$DF_XML"
  if grep -qF '<integer name="support_max_fps">120</integer>' "$DF_XML"; then
    sed -i '/<integer name="support_max_fps">120<\/integer>/d' "$DF_XML"
  fi
  if ! sed -n '/<integer-array name="fpsList">/,/<\/integer-array>/p' "$DF_XML" | grep -qF '<item>90</item>'; then
    sed -i '/<integer-array name="fpsList">/,/<\/integer-array>/{
      /<item>120<\/item>/a\        <item>90</item>
      /<item>60<\/item>/a\        <item>6</item>
    }' "$DF_XML"
  fi
  green "已修改 $DEVICE_FEATURES_XML"
else
  yellow "未找到 $DEVICE_FEATURES_XML，跳过 XML 修改"
fi

# 5.4b 伪装 BL 锁状态（BL_SPOOF=1 时把 files/bl_spoof.prop 追加进 system_ext/build.prop）
if [ "${BL_SPOOF:-0}" = "1" ] && [ -f "$ROOT/files/bl_spoof.prop" ]; then
  SP_PROP="$(find "$WORK/images/system_ext" "$WORK/images/mi_ext" -maxdepth 3 -name build.prop 2>/dev/null | head -n1 || true)"
  if [ -n "$SP_PROP" ]; then
    cat "$ROOT/files/bl_spoof.prop" >> "$SP_PROP"
    green "已追加伪装 BL 属性到 $SP_PROP"
  else
    yellow "未找到 system_ext/mi_ext build.prop，跳过伪装 BL"
  fi
fi

# 5.5 去 AVB 验证（修改 vbmeta 头 flags：禁用 hashtree + 禁用 verification）
if [ -f "$T_DIR/disable_avb.py" ]; then
  python3 "$T_DIR/disable_avb.py" "$WORK/firmware/images/vbmeta.img" "$WORK/firmware/images/vbmeta_system.img" || \
    yellow "disable_avb 处理异常，请检查"
fi

# 5.6 解锁谷歌国区限制 / 谷歌快速分享（对齐公开官改特性清单）
CN_GOOGLE_XML="$WORK/images/product/etc/permissions/cn.google.services.xml"
if [ -f "$CN_GOOGLE_XML" ]; then
  sed -i '/<feature name="cn.google.services" \/>/d; /<feature name="com.google.android.feature.services_updater" \/>/d' "$CN_GOOGLE_XML"
  green "已移除谷歌国区限制相关 feature"
else
  yellow "未找到 cn.google.services.xml，跳过谷歌限制解锁"
fi

# 5.7 用 Via 替换官方浏览器：优先自动下载官网最新版（VIA_AUTO=1），失败则用本地 files/apks/Via.apk
if [ "${VIA_AUTO:-1}" = "1" ] && [ ! -f "$ROOT/files/apks/Via.apk" ]; then
  mkdir -p "$ROOT/files/apks"
  python3 "$ROOT/via_fetch.py" --out "$ROOT/files/apks/Via.apk" --env-file "$ROOT/via.env" \
    || yellow "Via 自动下载失败（可能应用宝页面结构变化），如本地无 Via.apk 将跳过替换"
fi
if [ -f "$ROOT/files/apks/Via.apk" ]; then
  rm -rf "$WORK/images/product/priv-app/MIUIBrowser" "$WORK/images/product/app/MIUIBrowser"
  mkdir -p "$WORK/images/product/app/Via"
  cp -f "$ROOT/files/apks/Via.apk" "$WORK/images/product/app/Via/Via.apk"
  green "已用 Via 替换官方浏览器（预装到 product/app/Via）"
else
  yellow "未获得 Via.apk，保留官方浏览器"
fi


# 5.8 可选：江南烟雨断桥殇官改里的魔改 APK/文件，按原路径放进 files/common/ 会自动覆盖
#   例：files/common/product/priv-app/MIUISecurityCenter/MIUISecurityCenter.apk
#       files/common/product/priv-app/MiuiHome/MiuiHome.apk
#   覆盖动作已在步骤 5.1 执行

# 5.9 可选：KernelSU 修补 init_boot（需要自备 tools/ksu_lkm_patch/ 下的 ksud / ksuinit / *.ko）
if [ -d "$ROOT/tools/ksu_lkm_patch" ] && [ -f "$ROOT/tools/ksu_lkm_patch/ksud-x86_64-unknown-linux-musl" ]; then
  KS="$(ls "$ROOT/tools/ksu_lkm_patch"/ksud-x86_64-unknown-linux-musl 2>/dev/null | head -n1)"
  KI="$(ls "$ROOT/tools/ksu_lkm_patch"/ksuinit-aarch64 2>/dev/null | head -n1 || true)"
  KO="$(ls "$ROOT/tools/ksu_lkm_patch"/*.ko 2>/dev/null | head -n1 || true)"
  IB="$WORK/firmware/images/init_boot.img"
  if [ -n "$KS" ] && [ -n "$KI" ] && [ -n "$KO" ] && [ -f "$IB" ]; then
    cp -f "$IB" "$IB.orig"
    if "$KS" boot-patch --boot "$IB" --module "$KO" --init "$KI"; then
      PATCHED="$(ls -t "$ROOT"/*kernelsu*.img 2>/dev/null | head -n1 || true)"
      if [ -n "$PATCHED" ]; then mv -f "$PATCHED" "$IB"; green "init_boot 已注入 KernelSU"; else cp -f "$IB.orig" "$IB"; yellow "未找到 KernelSU 输出"; fi
    else
      cp -f "$IB.orig" "$IB"; yellow "KernelSU 注入失败，保留原 init_boot"
    fi
    rm -f "$IB.orig"
  else
    yellow "ksu_lkm_patch 文件不全，跳过 KernelSU"
  fi
fi

# 5.10 APK 静态补丁流程（不用模块；解码→改 smali/资源→重编译→对齐→签名→放回）
if [ "${APK_PATCH:-1}" = "1" ] && [ -d "$ROOT/apk_patch/patches" ] && ls "$ROOT"/apk_patch/patches/*/target.conf >/dev/null 2>&1; then
  bash "$ROOT/apk_patch/patch_apks.sh" "$WORK/images" || yellow "APK 补丁流程有失败项（继续后续步骤）"
fi

# 5.11 去除系统应用签名校验（services.jar：getMinimumSignatureSchemeVersionForTargetSdk → 0）
if [ "${SIGVERIFY_PATCH:-1}" = "1" ]; then
  bash "$ROOT/apk_patch/patch_services_sigverify.sh" "$WORK/images" \
    || yellow "签名校验去除补丁失败（继续；若 APK 补丁启用需检查）"
fi

# ---------------- 6. 重打包动态分区 ----------------
green "步骤 6/9 重打包 erofs 分区"
partitions=()
for p in "${DYNAMIC_PARTS[@]}"; do
  [ -d "$WORK/images/$p" ] && partitions+=("$p")
done
[ "${#partitions[@]}" -gt 0 ] || { red "没有可打包的分区"; exit 1; }

for p in "${partitions[@]}"; do
  fscfg="$WORK/images/config/${p}_fs_config"
  fctx="$WORK/images/config/${p}_file_contexts"
  if [ ! -f "$fscfg" ] || [ ! -f "$fctx" ]; then
    red "缺少 $p 的 fs_config/file_contexts（应为 $fscfg、$fctx）"; exit 1
  fi
  python3 "$T_DIR/fspatch.py" "$WORK/images/$p" "$fscfg" || yellow "fspatch $p 返回非零（继续）"
  python3 "$T_DIR/contextpatch.py" "$WORK/images/$p" "$fctx" None || yellow "contextpatch $p 返回非零（继续）"
  "$T_DIR/mkfs.erofs" --quiet -zlz4hc,9 -T 1230768000 --mount-point "/$p" \
    --fs-config-file "$fscfg" --file-contexts "$fctx" \
    "$WORK/super/$p.img" "$WORK/images/$p"
  eval "${p}_size=$(stat -c %s "$WORK/super/$p.img")"
  rm -rf "$WORK/images/$p"
  green "已生成 $p.img ($(eval echo \${${p}_size}))"
done

# ---------------- 7. lpmake 生成 super.img ----------------
green "步骤 7/9 lpmake 生成 super.img"
LPM_ARGS=(--metadata-size 65536 --super-name super --block-size 4096)
for p in "${partitions[@]}"; do
  size_var="${p}_size"; size="${!size_var}"
  LPM_ARGS+=(--partition "${p}_a:readonly:${size}:${GROUP}_a" --image "${p}_a=$WORK/super/$p.img")
  LPM_ARGS+=(--partition "${p}_b:readonly:0:${GROUP}_b")
done
LPM_ARGS+=(--device "super:${SUPER_SIZE}" --metadata-slots "${METADATA_SLOTS}")
LPM_ARGS+=(--group "${GROUP}_a:${GROUP_SIZE}" --group "${GROUP}_b:${GROUP_SIZE}")
LPM_ARGS+=(--virtual-ab -F --output "$WORK/super/super.img")
"$T_DIR/lpmake" "${LPM_ARGS[@]}"

# ---------------- 8. 压缩 & 打包 ----------------
green "步骤 8/9 生成 super.img.zst 并打 zip"
zstd -3 -T0 -f "$WORK/super/super.img" -o "$WORK/firmware/images/super.img.zst" --rm
# 可选：内置 TWRP（files/twrp/recovery.img 或 recovery.img.zst → firmware/images/recovery.img）
if [ -f "$ROOT/files/twrp/recovery.img" ]; then
  cp -f "$ROOT/files/twrp/recovery.img" "$WORK/firmware/images/recovery.img"
  green "已内置 TWRP recovery 镜像"
elif [ -f "$ROOT/files/twrp/recovery.img.zst" ]; then
  zstd -d -q -f "$ROOT/files/twrp/recovery.img.zst" -o "$WORK/firmware/images/recovery.img"
  green "已解压并内置 TWRP recovery 镜像（zst）"
fi
# 把动态分区 raw img 从 firmware/images 清掉（super 里已经包含）
for p in "${partitions[@]}"; do rm -f "$WORK/firmware/images/$p.img"; done
# 刷机脚本
cp -f "$ROOT/scripts/flash_all.sh" "$WORK/firmware/flash_all.sh"
chmod +x "$WORK/firmware/flash_all.sh"
cp -f "$ROOT/scripts/flash_all.bat" "$WORK/firmware/flash_all.bat" 2>/dev/null || true

# 版本号
OS_VER="${OS_VERSION:-${OTA_VERSION:-$(basename "$(dirname "${ROM_URL%%\?*}")")}}"
if ! echo "$OS_VER" | grep -qE '^OS[0-9]'; then OS_VER="$(date +%Y%m%d%H%M)"; fi
SUFFIX=""
if [ -n "$TAG_SUFFIX" ]; then SUFFIX="$(printf '%s' "$TAG_SUFFIX" | tr -c 'A-Za-z0-9._-' '-' | sed 's/^-*//; s/-*$//')"; fi

LABEL_SUFFIX=""
if [ "$OTA_DEVICE" = "K100" ]; then LABEL_SUFFIX="-k100"; fi
BASE_NAME="${ROM_PREFIX}-${OS_VER}${SUFFIX:+-$SUFFIX}${LABEL_SUFFIX}"
(cd "$WORK/firmware" && "$T_DIR/7zzs" a -tzip -y "$WORK/zip/${BASE_NAME}.zip" ./* >/dev/null)
MD5="$(md5sum "$WORK/zip/${BASE_NAME}.zip" | awk '{print $1}')"
ROM_NAME="${BASE_NAME}-${MD5:0:10}.zip"
mv -f "$WORK/zip/${BASE_NAME}.zip" "$ROOT/zip/${ROM_NAME}"

LABEL_NOTE=""
if [ "$OTA_DEVICE" = "K100" ]; then
  LABEL_NOTE="⚠️ 特别标注：本次基于 K100 固件构建（代号 warsaw，与 K90U 同源）。${OTA_WARNING}"
fi
cat > "$ROOT/file.log" <<EOF
ROM 构建日期: $(date)
系统包机型代号: ${CODENAME}
系统包机型名称: ${DEVICE_NAME}
固件来源标注: ${OTA_DEVICE}
系统包版本: ${OS_VER}
刷机包 MD5: ${MD5}
下载地址: ${ROM_URL}
适配特性: 参考酷安@江南烟雨断桥殇 公开官改特性清单（通用项自动实现 + 魔改APK覆盖位）
$( [ -f "$ROOT/via.env" ] && echo "Via: $(tr '\n' ' ' < "$ROOT/via.env")" )
${LABEL_NOTE}
EOF

{
  echo "rom_name=${ROM_NAME}"
  echo "release_tag=${OS_VER}${SUFFIX:+-$SUFFIX}${LABEL_SUFFIX}"
  echo "vendor_os_version=${OS_VER}"
  echo "zip_md5=${MD5}"
  echo "ota_device=${OTA_DEVICE}"
} >> "$BUILD_ENV"

green "步骤 9/9 完成：zip/$ROM_NAME"
green "（下一步由 workflow 把 zip 切成 1.5G 分卷并上传 Release）"
