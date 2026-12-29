#!/usr/bin/env bash
# 示例静态补丁脚本：在解包后的 APK 目录里执行
# 参数：$1 = 解码目录（apktool d 输出），$2 = 仓库根目录
# 可用工具：python3、sed、grep；目录里是 smali/ smali_classesN/、res/、AndroidManifest.xml 等
set -euo pipefail
DEC="$1"
ROOT="${2:-$(pwd)}"

# ---- 示例：把某个 smali 方法里的常量改掉（按实际反编译内容改）----
# FILE="$(grep -rl 'support_max_fps\|maxNotificationIcons' "$DEC"/smali* 2>/dev/null | head -n1 || true)"
# if [ -n "$FILE" ]; then
#   sed -i 's/const\/16 v0, 0x5/const\/16 v0, 0x7/' "$FILE"   # 改成 7
# fi

# ---- 示例：改资源布尔/整数（res/values/booleans.xml、integers.xml）----
# sed -i 's|<bool name="config_xxx">false</bool>|<bool name="config_xxx">true</bool>|' "$DEC/res/values/booleans.xml"

echo "[*] example: 此处还没有可用的真实补丁，请参照 apk_patch/README.md 编写"
