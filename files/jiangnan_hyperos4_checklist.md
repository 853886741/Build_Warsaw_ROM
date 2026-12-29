# 「江南烟雨断桥殇 / 伪装BL」HyperOS 4 正式版官改 —— 特性复刻对照表

依据用户提供的 12.4 更新贴完整特性清单整理（K90 Ultra / warsaw，官改版本 4.0.11.0，
安全补丁 2026-11-01，Android 17）。

**状态说明**：✅ = 构建时自动完成；◐ = 自动完成通用部分，或放文件即可；✗ = 需要对系统 APK 做静态修改
（`apk_patch/patches/`，参照 GitHub 开源实现如 HyperCeiler；不签名，靠 services.jar 去除签名校验）。

## 特性清单

| # | 特性 | 状态 | 本仓库实现 |
|---|---|---|---|
| 1 | 内置 TWRP | ◐ | 放 `files/twrp/recovery.img`，构建/刷机脚本自动带上 |
| 2 | 精简无用毒瘤垃圾 | ✅ | `files/apps_remove.txt` |
| 3 | 抑制 Analytics / MSA | ✅ | `files/apps_remove.txt` 删对应目录 |
| 4 | 补全刷新率选项：6hz=全局120、补全90hz | ◐ | `make.sh` 5.4（warsaw.xml fpsList 加 6/90/120）+ `mi_ext_build.prop` 高刷属性；「6hz=全局120」的选项映射需改 Settings/性能 APK |
| 5 | 去除 AVB 验证 | ✅ | `tools/disable_avb.py`（vbmeta + vbmeta_system） |
| 6 | 去除高温关闭传感器 | ✗ | APK 静态补丁（apk_patch） |
| 7 | 去除低电量提示音 | ✗ | SystemUI/Settings 资源 |
| 8 | 去除电池锁容 | ✗ | 电池/内核配置 |
| 9 | 去除电量和性能云控 | ◐ | 无公开开关；可 overlay Joyose 或删其云控组件 |
| 10 | 去除反诈应用云控上传列表 | ✗ | 安全组件 APK（APK 静态补丁 / apk_patch） |
| 11 | 去除电池 BAA 统计 | ✗ | 需 overlay |
| 12 | 去除无用 log | ✅ | `mi_ext_build.prop`（logd/offlinelog/stats_log 等） |
| 13 | 去除 设置-设备名/热点名 联网校验 | ✗ | Settings APK（APK 静态补丁 / apk_patch） |
| 14 | 去除 自动连招 黑名单 | ✗ | Joyose/性能 APK |
| 15 | 去除 扬声器白名单应用 | ✗ | vendor audio 配置（APK 静态补丁 / apk_patch） |
| 16 | 去除 电池满充电压策略 | ✗ | 电池/内核配置 |
| 17 | 去除 USB 调试/USB 安装/安全设置 联网校验 | ✗ | Settings APK（APK 静态补丁 / apk_patch） |
| 18 | 去除 ramdump | ✅ | `mi_ext_build.prop`（ro.logdumpd.enabled=0 等） |
| 19 | 去除桌面预加载 | ◐ | 需 MiuiHome overlay（未公开属性） |
| 20 | 解锁谷歌国区限制 | ✅ | `make.sh` 5.6（cn.google.services.xml） |
| 21 | 解锁谷歌快速分享 | ✅ | 同上 |
| 22 | 解锁锁屏「永不」选项 | ✗ | Settings/SystemUI 资源 |
| 23 | 解锁通知栏图标最多 7 个 | ✗ | SystemUI overlay 资源 |
| 24 | 解锁屏幕色彩风格 鲜艳/高级模式 | ✗ | Settings/display overlay |
| 25 | 解锁 CPU 温度墙全场景 105°（K90/K90U） | ✗ | thermal 配置，需 overlay |
| 26 | 强开全天候 AOD 最低 1Hz | ◐ | `warsaw.xml` support_aod_fullscreen=true + `ro.vendor.mi_sf.aod_mode_ddic_refresh_rate=1`；1Hz ddic 还需设备配置 |
| 27 | 强制显示桌面后台卡片敏感内容、秒截屏、强制截屏 | ✗ | MiuiHome/SystemUI APK（APK 静态补丁 / apk_patch） |
| 28 | 我的设备-附加功能-广告聚合 | ✗ | Settings APK（APK 静态补丁 / apk_patch） |
| 29 | 安全服务（手机管家）：去10s/温度/电池健康度数字化/三倍进游戏/狂暴引擎UI/电池上报云控/强开影院模式/去视频工具箱高温限制 | ✗ | 魔改安全中心 APK（APK 静态补丁 / apk_patch） |
| 30 | 应用包管理组件：无安全守护去广告 | ✗ | 魔改 APK（APK 静态补丁 / apk_patch） |
| 31 | 主题壁纸-智能助理：主题防恢复、主题破解 | ✗ | 魔改 APK（APK 静态补丁 / apk_patch） |
| 32 | 浏览器替换 Via | ✅ | 放 `files/apks/Via.apk` 自动替换 |
| 33 | 短信自动复制验证码 | ✗ | Mms APK（APK 静态补丁 / apk_patch） |
| 34 | 相机为官方原版 | ✅ | 不替换相机 |
| 34b | 去除系统应用签名校验 | ✅ | `apk_patch/patch_services_sigverify.sh` 改 services.jar（flasHH Chaton 方法） |
| 35 | 伪装 BL（假 AVB 状态属性） | ◐ | `BL_SPOOF=1` + `files/bl_spoof.prop` 追加 ro.boot.* 假属性（只能骗部分检测；PABL-FB 是独立 UEFI 引导项目，不是 ROM 内补丁） |

## 11.27 / 12.4 更新清单（附加功能等）

以下全部属于**改 Settings/SystemUI 资源与 smali** 才能实现的功能，需要把作者的魔改 APK
放进 `files/common/` 覆盖：

- 状态栏网速 1 秒刷新
- 去除应用通知折叠
- 附加功能入口迁移到「设置」一级页面
- 状态栏时钟显示秒数、WiFi 下隐藏信号角标、隐藏 WiFi 标准、隐藏 WiFi 网络活动指示器、隐藏锁屏指纹图标、锁屏通知下沉
- 始终隐藏移动网络类型图标、自定义移动网络类型文本内容、双排移动网络图标信号堆叠
- 隐藏桌面手势提示线、截图隐藏状态栏（12.4 已暂时移除）
- 锁屏时媒体通知卡片进度条光效、再次调整进度条光效逻辑
- 始终隐藏移动网络活动指示器
- 部分应用信息流场景刷新率错误修复
- 解除 K100PM( songyuan )扬声器白名单（仅 K100PM，与 warsaw 无关）

## 覆盖方法（如何做到 1:1）

1. 解包作者官改包或从你手机当前官改系统里提取对应 APK/文件（`/system_ext`、`/product`、`/system`）。
2. 按 `images/` 下的相对路径放到 `files/common/`，例如：
   - `files/common/product/priv-app/MIUISecurityCenter/MIUISecurityCenter.apk`
   - `files/common/product/priv-app/MiuiHome/MiuiHome.apk`
   - `files/common/product/overlay/...`
3. 重新跑构建，步骤 5.1 会 `cp -rf files/common/. images/` 覆盖。
4. 刷机前核对 APK 版本号与系统版本（作者 4.0.11.0 / Android 17 / 安全补丁 2026-11-01）。
