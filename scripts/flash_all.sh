#!/usr/bin/env bash
# 在已解锁 bootloader 的机上，把构建产出的镜像刷入。
# 需在同一目录下有 images/ 目录（由 Release 里的刷机包解压得到）。
set -euo pipefail
cd "$(dirname "$0")"
command -v fastboot >/dev/null 2>&1 || { echo "缺少 fastboot（platform-tools）"; exit 1; }
fastboot devices | grep -q 'device' || { echo "未检测到 fastboot 设备，先手动进 bootloader"; exit 1; }

echo "[!] 将刷入 super / vbmeta / vbmeta_system / init_boot 等镜像。"
echo "[!] 请确认你的机型是 REDMI K90 Ultra (warsaw) 且已解锁 BL。"
read -r -p "继续? [y/N] " ans
[ "${ans:-N}" = "y" ] || exit 0

if [ -f images/super.img.zst ]; then
  echo "[+] 解压 super.img.zst"
  zstd -d -f images/super.img.zst -o super.img
  SUPER_IMG=super.img
elif [ -f images/super.img ]; then
  SUPER_IMG=images/super.img
else
  echo "找不到 super.img(.zst)"; exit 1
fi

fastboot flash super "$SUPER_IMG"
for p in vbmeta vbmeta_system boot init_boot vendor_boot dtbo pvmfw recovery; do
  if [ -f "images/$p.img" ]; then
    echo "[+] fastboot flash $p"
    fastboot flash "$p" "images/$p.img"
  fi
done

echo "[+] 刷入完成，继续启动系统"
fastboot reboot
