# ============================================================
# Build_Warsaw_ROM 机型配置
# 目标机型：REDMI K90 Ultra（设备代号 warsaw，型号 M332BF）
# 平台：高通 SM8750（sun），GKI 6.6，Android 16/17 HyperOS
# 数据来源：warsaw 公开设备树（LineageOS 24.0）BoardConfig
# ============================================================

CODENAME="warsaw"
DEVICE_NAME="REDMI K90 Ultra"
DEVICE_FEATURES_XML="warsaw.xml"

# --- super 分区参数（刷机前务必用本机确认）---
# 若板子实际分区表不同，请改成：adb shell blockdev --getsize64 /dev/block/by-name/super
SUPER_SIZE=13421772800          # BOARD_SUPER_PARTITION_SIZE（12.5 GiB）
GROUP="qti_dynamic_partitions"
GROUP_SIZE=13411287040          # BOARD_QTI_DYNAMIC_PARTITIONS_SIZE（约 12.49 GiB）
METADATA_SLOTS=3

# --- 动态分区列表（存在才处理，mi_ext 为可选）---
DYNAMIC_PARTS=(mi_ext odm product system system_dlkm system_ext vendor vendor_dlkm)

# --- 构建产物命名前缀 ---
ROM_PREFIX="Warsaw-HyperOS"

# --- 伪装 BL 锁状态（追加 ro.boot.* 假属性，默认开，可改 0 关闭）---
BL_SPOOF=1
# --- 可选：内置 TWRP（把 recovery 镜像放到 files/twrp/recovery.img，或用 recovery.img.zst）---
# --- 自动下载 Via 最新版（从官网跳转的应用宝页面解析 apkUrl）---
VIA_AUTO=1
# --- 启用 APK 静态补丁流程（apk_patch/patches/*/patch.sh）---
APK_PATCH=1
# --- 去除系统应用签名校验（修改 services.jar，flasHH Chaton《去除验证》方法）---
SIGVERIFY_PATCH=1

