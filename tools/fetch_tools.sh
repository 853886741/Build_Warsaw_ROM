#!/usr/bin/env bash
# 下载构建所需的静态工具（来自公开的 CypressFjord/Build_Myron_ROM 仓库，分支 Android17）
# 如担心分支变动，可把 BASE 改成某个具体 commit 的 raw 地址。
set -euo pipefail
cd "$(dirname "$0")"

BASE="${TOOLS_BASE:-https://raw.githubusercontent.com/CypressFjord/Build_Myron_ROM/Android17/tools}"
FILES=(
  7zzs blockimgdiff.py contextpatch.py e2fsdroid extract.erofs fspatch.py
  lpmake lpunpack.py magiskboot mke2fs mkfs.erofs payload_extract
  rangelib.py sparse_img.py update_metadata_pb2.py utils.py
)

for f in "${FILES[@]}"; do
  if [ -s "$f" ]; then
    continue
  fi
  echo "[+] 下载 $f"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL -o "$f" "$BASE/$f"
  else
    wget -q -O "$f" "$BASE/$f"
  fi
done

chmod +x 7zzs e2fsdroid extract.erofs lpmake magiskboot mke2fs mkfs.erofs payload_extract 2>/dev/null || true
echo "[+] 工具就绪：$(ls | tr '\n' ' ')"
