#!/usr/bin/env python3
"""在 baksmali 反编译出的目录里，把调用 getMinimumSignatureSchemeVersionForTargetSdk 的位置
替换成 const/4 vX, 0x0（去除系统应用签名方案强制校验；参考 flasHH Chaton《去除验证》文档）。
输出：最后一行打印替换次数。
"""
import os
import re
import sys

TARGET = "Landroid/util/apk/ApkSignatureVerifier;->getMinimumSignatureSchemeVersionForTargetSdk(I)I"
PAT = re.compile(
    r"invoke-static\s+\{[^}]*\},\s*" + re.escape(TARGET) + r"\s*\n\s*move-result\s+([vp]\d+)\s*"
)


def main():
    root = sys.argv[1]
    total = 0
    for dirpath, _, files in os.walk(root):
        for fn in files:
            if not fn.endswith(".smali"):
                continue
            p = os.path.join(dirpath, fn)
            with open(p, "r", encoding="utf-8", errors="replace") as f:
                s = f.read()
            if TARGET not in s:
                continue
            new, n = PAT.subn(lambda m: f"const/4 {m.group(1)}, 0x0\n", s)
            if n:
                with open(p, "w", encoding="utf-8") as f:
                    f.write(new)
                total += n
                print(f"[patched] {p} ({n})", file=sys.stderr)
    print(total)


if __name__ == "__main__":
    main()
