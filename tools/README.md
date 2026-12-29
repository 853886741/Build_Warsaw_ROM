# 工具目录

构建用到的静态二进制不直接提交，由 `fetch_tools.sh` 从公开仓库
`CypressFjord/Build_Myron_ROM` 的 `Android17` 分支 `tools/` 下载：

- `7zzs` — 7-Zip（解 zip、打 zip）
- `payload_extract` — OTA `payload.bin` 解包
- `extract.erofs` / `mkfs.erofs` — erofs 解包 / 重打包
- `lpmake` — 生成动态分区 `super.img`
- `magiskboot` — 引导镜像修补（可选）
- `fspatch.py` / `contextpatch.py` — 修复 fs_config / file_contexts
- `disable_avb.py`（本仓库自带）— 改 vbmeta flags 禁用 AVB
- `ksu_lkm_patch/`（需自备）— KernelSU 的 init_boot 注入文件

想固定版本，把 `fetch_tools.sh` 里的 `BASE` 换成某个 commit 的 raw 地址即可。
这些工具多为 AOSP / 第三方开源项目（MIT/Apache 等），保留原始许可，仅供学习。
