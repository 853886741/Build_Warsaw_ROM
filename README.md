# Build_Warsaw_ROM

红米 **K90 Ultra（warsaw，型号 M332BF，SM8750 / HyperOS 4）** 的 **自动化官改** GitHub 仓库模板。
思路与 [CypressFjord/Build_Myron_ROM](https://github.com/CypressFjord/Build_Myron_ROM) 一致：

```
官方完整卡刷包 zip
   └─(7zzs) payload.bin
        └─(payload_extract) 各分区 img
             ├─ 非动态分区（boot/vbmeta/vbmeta_system/init_boot…）→ firmware/images/
             └─ 动态分区（system/product/vendor/system_ext/odm/mi_ext…）
                    └─(extract.erofs) 解出文件树 images/<分区>/
                             ├─ 追加 build.prop
                             ├─ 删预装 App
                             ├─ 改 device_features/warsaw.xml
                             ├─ 打 disable_avb（改 vbmeta flags）
                             └─(mkfs.erofs) 重打包 super/<分区>.img
                                    └─(lpmake) super.img → super.img.zst
                                         └─ 7zzs 打包成 zip → GitHub Release
```

## 一、准备

1. GitHub 账号；手机已 **解锁 bootloader**（fastboot 能刷）。
2. 手机当前版本与你选的官方包版本一致，或愿意整包刷入。
3. **可选**：一个 warsaw 的官方完整 OTA zip 直链。
   - 默认**不需要**你填：workflow 的 `ota_fetch.py` 会自动从
     <https://xmfirmwareupdater.com/hyperos/warsaw/> 的 RSS/详情页解析最新稳定版完整包直链。
   - 想手动指定时在 Actions 里填 `URL`，或在本地 `bash make.sh <直链>`。
   - 手动找包：<https://xmfirmwareupdater.com/hyperos/warsaw/>（选 full/ota 完整包，别选 incremental）。

## 二、建仓库并推送

在 GitHub 新建一个空仓库（比如 `Build_Warsaw_ROM`，公开/私有都行），然后：

```bash
cd Build_Warsaw_ROM
git init
git add .
git commit -m "init: K90U (warsaw) auto mod build"
git branch -M main
git remote add origin https://github.com/<你的用户名>/Build_Warsaw_ROM.git
git push -u origin main
```

工具二进制不在 git 里，CI 第一步会自动下载（`tools/fetch_tools.sh`）。
第一次推送后到仓库 **Settings → Actions → General**，确认 Workflow permissions 为
“Read and write permissions”（上传 Release 需要）。

## 三、自动构建（推荐）

### 1) 定时自动构建（全自动、无需填任何值）

仓库自带 workflow `Build Warsaw ROM`，已配置：

- **每天北京时间 04:00（UTC 20:00）自动检查** xmfirmwareupdater.com 上 `warsaw` 的最新稳定版完整
  OTA（RSS → 详情页 → /go/ 跳转 → 解析出真实 `bigota/cdnorg` 直链，见 `ota_fetch.py`）
- 有新版本就自动构建、自动切片、自动发 Release
- 已有同版本 Release 时自动跳过（用 `gh release view <tag>` 判断）

也就是说 push 完代码去睡觉，第二天醒来 Release 里就会有新包。

### 2) 手动触发

Actions → **Build Warsaw ROM** → **Run workflow**，参数：

| 参数 | 说明 |
|---|---|
| `DEVICE` | `k90u`（默认，优先）/ `k100` / `warsaw` |
| `URL` | 留空 = 自动找最新；填了 = 用你给的直链 |
| `ALLOW_K100_FALLBACK` | 默认开：K90U 没有可用包时自动用 K100 固件，**并加标注** |
| `TAG_SUFFIX` | 可空，例如 `test1` |
| `UPLOAD_GITHUB` | 是否发 Release |

### 3) K90U / K100 规则与标注

K90U（Redmi K90 Ultra）与 K100（Redmi K100）共用代号 `warsaw`、固件同源。

- 优先用 **K90U** 的包（标题含 `Redmi K90 Ultra`）
- K90U 没有新包而 K100 有时（`ALLOW_K100_FALLBACK` 开启）：自动改用 K100 包，并且：
  - **文件名**带 `-k100`：`Warsaw-HyperOS-<版本>-k100-<md5>.zip`
  - **Release tag** 带 `-k100`：`<版本>-k100`
  - **Release 说明**写有「⚠️ 特别标注：本次基于 K100 固件构建（代号 warsaw，与 K90U 同源）」
  - 终端日志里也会打 `ota_device: K100`
- 想强制只用 K90U：`ALLOW_K100_FALLBACK` 不勾选
- 想强制 K100：`DEVICE=k100`

### 4) 本地自己跑

```bash
# 1. 自动找最新 OTA 直链（输出 ota.env）
python3 ota_fetch.py --device k90u --allow-k100 --env-file ota.env
# 2. 用这个地址跑构建（Linux/Ubuntu，需 root）
source ota.env
ROM_URL="$ota_url" OTA_VERSION="$ota_version" OTA_DEVICE="$ota_device" OTA_WARNING="$ota_warning"   bash make.sh
```

依赖：Ubuntu 20.04+、python3、aria2、p7zip/7zz、zstd、protobuf、root（`make.sh` 会自提权）。

> Release 单文件上限 2GB，所以 workflow 按 1.5GB 切片；全部下载后 `cat` 合并成一个 zip。

## 四、刷机

解压得到的 zip，在已解锁 BL、进 fastboot 的机器上：

```bash
# Linux / macOS：进入固件目录
bash flash_all.sh
# Windows：双击 flash_all.bat（需 platform-tools 在 PATH）
```

脚本会 `fastboot flash super` 刷入重建的 super，并顺带刷 `vbmeta`、`vbmeta_system`、
`boot`、`init_boot`、`vendor_boot`、`dtbo`、`pvmfw`（都是原始 ROM 里的镜像）。
第一次刷完建议 `fastboot -w` 清 data（会丢数据，先备份），再开机。

不想用脚本也可以手动：

```bash
zstd -d images/super.img.zst -o super.img
fastboot flash super super.img
fastboot flash vbmeta images/vbmeta.img
fastboot flash vbmeta_system images/vbmeta_system.img
fastboot reboot
```

## 五、自定义你的官改

| 要改什么 | 改哪里 |
|---|---|
| 追加系统属性（流畅度、音效、快充、日志等） | `files/mi_ext_build.prop` |
| 精简预装 App | `files/apps_remove.txt`（一行一个 `images/` 下相对路径） |
| 覆盖任意系统文件（thermald、字体、xml、apk…） | `files/common/` 下按分区路径放 |
| 改 AOD / 高刷等机型特性 | `make.sh` 步骤 5.4（`warsaw.xml` 的 `sed`） |
| 去 AVB 验证 | `tools/disable_avb.py`（默认已对 vbmeta、vbmeta_system 打 flags） |
| KernelSU 注入 init_boot | 在 `tools/ksu_lkm_patch/` 放 `ksud-x86_64…`、`ksuinit-aarch64`、`*.ko` |
| 新增补丁（如相机、NFC、CPU 调度） | 在 `make.sh` 步骤 5 里加一段 |
| 机型/分区大小 | `config.sh`（`CODENAME`、`SUPER_SIZE`、`GROUP_SIZE`） |
| 魔改 APK / 堆叠桌面 | 用 `apk_patch/patches/<名字>/`（apktool 静态修改，**不签名**）或按原路径放进 `files/common/` |
| 浏览器换 Via | 已内置 `files/apks/Via.apk`（7.7.0 静态）；没有静态文件时才用 `VIA_AUTO=1` 自动从官网抓最新 |
| 去除系统应用签名校验 | 自动：`apk_patch/patch_services_sigverify.sh` 改 services.jar（参考 flasHH Chaton《去除验证》） |
| 自动 OTA 数据源 | `ota_fetch.py`（xmfirmwareupdater RSS + 详情页解析） |

### 对齐「江南烟雨断桥殇 / 伪装BL」HyperOS 4 正式版官改

完整的 12.4 更新特性清单（内置TWRP、精简、刷新率、AVB、去高温/低电提示音/锁容、去云控、
去 USB 联网校验、谷歌解锁、通知栏图标7个、AOD 1Hz、CPU 温度墙、附加功能、手机管家/包管理/
主题/短信魔改、Via、伪装BL 等）的逐条复刻状态见：
[`files/jiangnan_hyperos4_checklist.md`](files/jiangnan_hyperos4_checklist.md)
（旧版对照表 `files/jiangnan_compat.md` 也保留）。

一句话：**系统级、文件级的都自动化了；闭源魔改 APK 用 `apk_patch/` 静态改（不签名，
  同时自动去除 services.jar 签名校验）或在 `files/common/` 覆盖，做到效果一模一样**。

- 伪装 BL：`config.sh` 的 `BL_SPOOF=1`（默认开）会把 `files/bl_spoof.prop` 的假 ro.boot.*
  属性追加到 system_ext/mi_ext build.prop；只是属性层面，骗不过所有检测。
- 内置 TWRP：已内置 `files/twrp/recovery.img.zst`（recovery_a.img，sha256 `e6fed672…`，解压后
  104857600 字节，与 warsaw recovery 分区等大），构建时自动解压进 `images/recovery.img` 并刷入。
- Via：`files/apks/Via.apk` 是 7.7.0 静态内置；若删除该文件且 `VIA_AUTO=1`，会自动从官网
  （viayoo.com 跳转的应用宝页面）解析最新 APK 下载并校验 MD5。
- APK 签名：`apk_patch/patch_apks.sh` 回编译后**不再签名**；`SIGVERIFY_PATCH=1` 时用
  baksmali/smali 改 `services.jar`：把所有
  `invoke-static {v0}, Landroid/util/apk/ApkSignatureVerifier;->getMinimumSignatureSchemeVersionForTargetSdk(I)I`
  + `move-result v0` 换为 `const/4 v0, 0x0`（文档说一般 4 处），并清掉旧的 services oat。
- 相关但独立的项目：[WASDDestroy/post-abl-fastboot](https://github.com/WASDDestroy/post-abl-fastboot)
  是高通平台 Post-ABL UEFI 引导/Fastboot 项目（支持 warsaw），**不是 ROM 内补丁**，要单独刷；
  若需要 NO_AVB、数据保留刷入等特性请按它的 README 操作。

> 注意：作者贴子里明确写了「K90至尊的包仅支持K90至尊刷入，不支持同产品代号机型K100，不可通刷」。
> 本仓库按你的要求仍保留 K100 回退（并强制标注 `-k100`）；跨机型刷前请确认或清数据。
> 另外作者清单的版本是 4.0.11.0（2026-11 安全补丁），自动 OTA 已能拿到更新的
> OS4.0.100.1.XHPCNXM（2026-12-17），APK 版本可能对不上，覆盖前核对版本号。

`SUPER_SIZE` 等默认取自 warsaw 公开设备树：super = `13421772800`，
动态分区组 `13411287040`。如果你用 `adb shell blockdev --getsize64 /dev/block/by-name/super`
查到的值不同，以本机为准，改 `config.sh` 后重跑。

## 六、排错

- **`lpmake` 报错 / 刷不进 super**：`SUPER_SIZE`、`GROUP_SIZE` 不对，或 zip 里混入了别的版本；
  重新确认本机 super 大小与包版本。
- **缺少 `images/config/<分区>_fs_config`**：`extract.erofs` 没生成配置，检查是否漏跑解包步骤。
- **开机卡 LOGO / 进 recovery**：多半是删多了 App 或属性不兼容；用 `files/` 回退重编，
  或直接 fastboot 刷原厂包恢复。
- **GitHub Actions 磁盘不足**：已用 `maximize-build-space` 扩了 8G swap；仍不够就把
  不需要的原始镜像从 `firmware/images` 里剔除后重试。
- **RAM/时间超限**：`lpmake` 与 `zstd` 建议用默认并行度，别改高。

## 七、参考项目（都是公开的）

- <https://github.com/CypressFjord/Build_Myron_ROM> — 本模板的蓝本（K90 Pro Max 官改自动构建）
- <https://github.com/toraidl/hyperos_port> — HyperOS 一键移植（含完整 README 教程）
- <https://github.com/toraidl/HyperOS-Port-Python> — HyperOS 3.0 移植工具（功能更全）
- <https://github.com/QyzROM/HyperOS> — 官改流程文件参考
- <https://github.com/ColdWindScholar/MIO-KITCHEN-SOURCE> — MIO-KITCHEN ROM 工具
- <https://github.com/lrqtech/android_device_xiaomi_warsaw_lineage24> — warsaw 设备树（分区表来源）

## 免责声明

仅供个人学习与自用。修改系统分区、解锁、关 AVB 会导致失去保修、部分 App 检测异常，
操作不当会变砖；请先准备好原厂线刷包与救援手段。
