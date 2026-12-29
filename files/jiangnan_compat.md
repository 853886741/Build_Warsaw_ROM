# 参考「江南烟雨断桥殇」公开官改特性 —— 一键复刻对照表

> 依据作者在酷安公开的《REDMI K90 Pro Max HyperOS_3.0.303.0 官改》特性清单整理。
> 他的官改 = 底包 + 系统级脚本修改 + **若干魔改 APK**。后者闭源（没有公开 smali/补丁源码），
> 本仓库把能自动化的全部做了；魔改 APK 部分请放到 `files/common/` 下对应路径（构建时自动覆盖），
> 或者放到 `files/common-files/` 再手动拷到 filess/common。

| 作者特性 | 本仓库状态 | 实现位置 |
|---|---|---|
| 官方底包 / 保持官方加密 / 保持 EROFS | ✅ 自动 | `make.sh` 步骤 4、6 |
| 去除 AVB 验证 | ✅ 自动 | `tools/disable_avb.py`（vbmeta + vbmeta_system） |
| ROOT 不内置 | ✅ 默认不注入 | 需要 KSU 才放 `tools/ksu_lkm_patch/` |
| 精简无用 APK 和进程 | ✅ 自动 | `files/apps_remove.txt`（已按清单预配） |
| 刷新率 6/60/90/120 档 + 全局高刷 | ◐ 档位/属性已做 | `make.sh` 5.4 + `files/mi_ext_build.prop`；作者那套「设置项映射」需改 APK |
| 关闭 ramdump / 离线日志 | ✅ 自动 | `files/mi_ext_build.prop` |
| Dex2oat 核心分配调整 | ✅ 自动 | `files/mi_ext_build.prop` |
| 解锁谷歌快速分享 / 解除国区限制 | ✅ 自动 | `make.sh` 5.6（`cn.google.services.xml`） |
| 抑制 Analytics / MSA | ✅ 删除对应目录 | `files/apps_remove.txt` |
| 浏览器替换为 Via | ✅ 放入 `files/apks/Via.apk` 即自动替换 | `make.sh` 5.7 |
| 添加官方最新版堆叠桌面 | ◐ 需提供新版 `MiuiHome.apk` | 放 `files/common/product/priv-app/MiuiHome/` |
| 手机管家魔改（去10s、温度电池数字、三倍进游戏、狂暴引擎UI、焕新存储、去电池云控） | ◐ 需魔改 APK | 放 `files/common/.../MIUISecurityCenter.apk` |
| 应用包管理组件（无安全守护去广告） | ◐ 需魔改 APK | 同上，按实际包路径 |
| 主题壁纸 / 智能助理（主题防恢复、主题破解） | ◐ 需魔改 APK | 同上 |
| 电量和性能（去云控） | ◐ 需魔改 APK / 删 Joyose | 同上 |
| 短信（验证码自动提取） | ◐ 需魔改 APK | 同上 |
| 安全组件（去反诈、去除应用上传列表） | ◐ 需魔改 APK | 同上 |
| 去除高温关闭传感器 | ✗ 未公开，需 overlay | — |
| 桌面预加载关闭 | ✗ 未公开，需 overlay / 属性 | — |
| 网速 1s 刷新 | ✗ 未公开，需 overlay | — |
| 通知栏图标最大 7 个 | ✗ 未公开，需 overlay | — |
| 解除安全音量提示 | ✗ 未公开，需 overlay | — |
| 去除应用通知默认折叠 | ✗ 未公开，需 overlay | — |
| 我的设备-附加功能-广告聚合 | ◐ 部分（删广告组件） | `files/apps_remove.txt` |
| GPU 升频策略 / 后台内存策略 | ◐ 部分属性 | `files/mi_ext_build.prop` |

> ✅ = 构建时自动完成；◐ = 自动完成通用部分/或提供文件即可；✗ = 需要作者未公开的 APK 补丁才能 1:1。
> 想做到「一模一样」，把作者官改包里的**那些魔改系统 APK / 文件按原路径**放到 `files/common/`
> 下，自动覆盖后重新构建即可。

## 魔改 APK 怎么放

在解包后的 `images/` 目录树里找到对应路径，例如：

```
files/common/product/priv-app/MIUISecurityCenter/MIUISecurityCenter.apk
files/common/product/priv-app/MiuiHome/MiuiHome.apk
files/common/product/app/MIUIPackageInstaller/...
files/common/system_ext/app/Mms/...
```

文件路径 = `images/` 去掉 `images/` 前缀。构建步骤 5.1 会 `cp -rf files/common/. images/`。

提示：作者清单里的 APK 魔改基于 HyperOS 3.0.303（Android 16）；本仓库自动 OTA 目前拿到的是
warsaw 的 OS4.0.100.1（Android 17），APK 版本可能对不上，装之前核对应用版本号。
