#!/usr/bin/env python3
"""禁用 vbmeta / vbmeta_system 的 AVB 校验（原地改 header flags）。

AvbVBMetaImageHeader（256 字节）里：
  offset 0x00  magic "AVB0"
  offset 0x78  flags (4 字节，小端)
      bit 24 = AVB_VBMETA_IMAGE_FLAGS_HASHTREE_DISABLED
      bit 25 = AVB_VBMETA_IMAGE_FLAGS_VERIFICATION_DISABLED
这里把两个 bit 都置 1（0x03000000）。

前提：设备已解锁 bootloader（解锁后刷入修改过的 vbmeta 才会生效）。
只改 flags、不改签名，与 magiskboot hexpatch 思路一致；若你的机型对
vbmeta 签名强校验，需要改成用 avbtool 重新生成并签名。
"""
import struct
import sys

MAGIC = b"AVB0"
FLAGS_OFFSET = 0x78
HASHTREE_DISABLED = 1 << 24
VERIFICATION_DISABLED = 2 << 24
BOTH = HASHTREE_DISABLED | VERIFICATION_DISABLED


def patch(path: str) -> bool:
    try:
        with open(path, "rb") as f:
            data = bytearray(f.read())
    except FileNotFoundError:
        print(f"[!] 跳过 {path}: 文件不存在")
        return False
    if data[:4] != MAGIC:
        print(f"[!] 跳过 {path}: 不是 AVB 镜像（magic={data[:4]!r}）")
        return False
    if len(data) < FLAGS_OFFSET + 4:
        print(f"[!] 跳过 {path}: 文件太小")
        return False
    flags = struct.unpack_from("<I", data, FLAGS_OFFSET)[0]
    new = flags | BOTH
    if new == flags:
        print(f"[=] {path}: 已禁用 (flags=0x{flags:08x})")
        return True
    struct.pack_into("<I", data, FLAGS_OFFSET, new)
    with open(path, "wb") as f:
        f.write(data)
    print(f"[+] {path}: flags 0x{flags:08x} -> 0x{new:08x}")
    return True


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("用法: disable_avb.py <vbmeta.img> [vbmeta_system.img ...]")
        sys.exit(2)
    ok = True
    for p in sys.argv[1:]:
        ok = patch(p) and ok
    sys.exit(0 if ok else 1)
