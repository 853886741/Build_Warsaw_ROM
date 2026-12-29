# APK 静态补丁（不用模块，直接改系统 APK）

思路：找到要改的官方系统 APK → `apktool` 反编译 → 照着开源仓库里的**目标类/方法/字段**
改 smali 或资源（res/values、xml）→ `apktool` 回编译 → `zipalign` → 放回 `images/` 对应位置
（不签名）→ 重新打包 super。

## 目录结构

```
apk_patch/
├── patch_apks.sh            # 流程脚本：遍历 patches/*/
└── patches/
    └── <补丁名>/
        ├── target.conf      # 一行：target=product/priv-app/SystemUI/SystemUI.apk（images 下相对路径）
        ├── patch.sh         # 在解码目录里执行的修改脚本（$1=解码目录，$2=仓库根）
        └── disabled         # 存在则跳过（示例用）
```

`make.sh` 步骤 5.10 会在重打包 super 前自动跑 `apk_patch/patch_apks.sh images/`（`config.sh` 里
`APK_PATCH=1` 开启）。构建机需要 `apktool apksigner zipalign default-jre-headless`（workflow 已装）。

## 编写步骤

1. **定位目标 APK**：看 `files/debloat_list.md` 或在解包后的 `images/` 里找，例如：
   - 状态栏/通知相关 → `product/priv-app/SystemUI/SystemUI.apk`
   - 设置附加功能/设备名/热点/锁屏永不/USB 校验 → `product/priv-app/Settings/Settings.apk`（或 `MiuiSettings`）
   - 手机管家 → `product/priv-app/MIUISecurityCenter/MIUISecurityCenter.apk` 等（按实际）
   - 桌面 → `product/priv-app/MiuiHome/MiuiHome.apk`
   - 短信 → `product/app/Mms/Mms.apk` 或 `system_ext/app/Mms/...`
2. **写 `target.conf`**：填真实路径。
3. **写 `patch.sh`**：在解码目录里用 `python3`/`sed` 改文件。改 smali 前先用 `grep -rn` 找类和方法。
4. **删掉 `disabled`** → 构建 → `work_apk/<补丁名>/` 里有解码目录、回编译日志。

## 不签名 + 去除签名校验（按你要求）

- `patch_apks.sh` 回编译 APK 后**不做 apksigner 签名**，只做 `zipalign`，直接放回 `images/`。
- 系统会因签名不一致拒绝启动改过的系统 APK，所以 `make.sh` 5.11 会自动执行
  `apk_patch/patch_services_sigverify.sh`，按 flasHH Chaton《去除验证》（转载自白羊唐黎明）的方法改
  `services.jar`：
  - 用 baksmali 反编译 `classes*.dex`，找到
    `invoke-static {v0}, Landroid/util/apk/ApkSignatureVerifier;->getMinimumSignatureSchemeVersionForTargetSdk(I)I`
    + `move-result v0`；
  - 替换为 `const/4 v0, 0x0`（文档说一般 4 处，脚本全部替换）；
  - 重新 smali 编译 + 重打包 services.jar；
  - 删除 `system/framework/oat/arm64/services.art|odex|vdex`，让系统开机重新 dex2oat。
  - 依赖：`java`（default-jre-headless），baksmali/smali 3.0.10 jar 首次自动下载到 `apk_patch/tools/`。
- 开关：`config.sh` 的 `SIGVERIFY_PATCH=1`。
- 限制与备选：该方法来自 Android 15 的实践（CSDN/酷安同款），warsaw 的 HyperOS 4（Android 17）
  上方法名/调用点可能变化，脚本会统计替换次数并在 0 处时报错；如果改完仍被拒，可再研究
  `PackageManagerServiceUtils.verifySignatures` 强制返回 true 之类的更强补丁（需要针对真实
  services.jar 反编译确认，脚本里留了 `apk_patch/patches/` 的位置）。
- **强烈建议**：先把改好的 `services.jar`/APK 备份，刷前确认能进 fastboot/刷回原厂包。

## 开源仓库参考（找 hook 的目标类/方法，再改 smali）

### 1. ReChronoRain/HyperCeiler（Xposed 模块，代码公开）

<https://github.com/ReChronoRain/HyperCeiler>

它用 Xposed hook 实现各种特性，hook 里写着的**目标类名/方法名/字段名/常量**，就是你需要
在 smali 里改的位置。仓库路径（`library/libhook/src/main/java/com/sevtinge/hyperceiler/libhook/rules/`）：

| 特性 | 参考文件 |
|---|---|
| 状态栏网速每秒刷新 | `systemui/statusbar/network/NetworkSpeedSec.java` |
| 状态栏图标（隐藏/样式） | `systemui/statusbar/icon/all/StatusBarIcon.java` |
| 状态栏设置开关 | `systemui/StatusBarSettings.java` |
| 自定义刷新率 | `misettings/CustomRefreshRate.kt`、`powerkeeper/CustomRefreshRate.java` |
| 锁屏通知显示/下沉 | `systemui/lockscreen/NotificationShowOnKeyguard.kt` |
| 锁屏/AOD 限制解除 | `aod/UnlimitedLockscreenSets.java`、`app/Aod.java` |
| 通知管理/通知删除 | `systemframework/others/AllowManageAllNotifications.java`、`DeleteOnPostNotification.kt` |
| 指纹传感器相关 | `systemframework/others/DisableRemoveFingerprintSensorConfig.kt` |

用法：在仓库里搜特性对应的 hook 类 → 看它 `hookMethod("com.xxx.Yyy", "method", ...)`、改的字段、
`XSharedPreferences` 里的 key / 常量 → 去 `work_apk/<补丁>/dec/smali*/` 里 `grep -rn` 同类名/方法，
把判断分支/默认值改成目标值（如把某 `const/16 v0, 0x5` 改成 `0x7`、把 `if-eqz` 分支改 `if-nez`、
把返回 false 的方法改 true 等）。

### 2. ColdP/HyperChanger（HyperOS 4 定制）

<https://github.com/ColdP/HyperChanger>

HyperOS 4 的控制中心 / SystemUI / 锁屏 / 相机定制，公开了目标类和 hook 逻辑，可对照。

### 3. MonwF/customiuizer（Pengeek，状态栏/系统增强）

<https://github.com/MonwF/customiuizer>

### 4. 其他

- 系统应用签名验证去除思路：flasHH Chaton 文档 `modify/xi-tong-ying-yong-qian-ming-yan-zheng/qu-chu-yan-zheng`
- 静态 smali 修改通用方法：`apktool d` → 改 smali → `apktool b` → 对齐（不签名，靠 services.jar 补丁放行）

> 提醒：这些开源项目是 Xposed 运行时 hook；本仓库是在**刷机前把等价逻辑写进 APK**。
> 两者目标类/方法一致，但代码形态不同（hook 代码 → 静态 smali），需要逐个改、逐个测。
> 改完先只改一个 APK、清数据刷入验证，再累计。
