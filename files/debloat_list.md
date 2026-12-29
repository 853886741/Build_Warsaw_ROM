# K90U（warsaw）HyperOS 4 精简清单（含删除路径）

> 说明：`images 相对路径`就是构建脚本 `files/apps_remove.txt` 里填的写法（相对解包后的 `images/`）；
> `设备路径`是相对手机根目录的真实挂载路径，二者一一对应。
> 不同 HyperOS 版本目录名可能有细微差别；`make.sh` 对不存在的路径会直接忽略，不会报错。
> **A 档**可放心删；**B 档**按需删；**C 档**是系统/官改依赖，别删。

## A 档：推荐删除（广告 / 统计 / 云控 / 小游戏 / 推广）

| 应用/目录 | images 相对路径 | 设备路径 | 说明 |
|---|---|---|---|
| AnalyticsCore | `product/app/AnalyticsCore` | `/product/app/AnalyticsCore` | 数据统计 |
| HybridPlatform | `product/app/HybridPlatform` | `/product/app/HybridPlatform` | 统计/平台服务 |
| MiTrustService | `product/app/MiTrustService` | `/product/app/MiTrustService` | 可信服务/统计 |
| MIUIgreenguard | `product/app/MIUIgreenguard` | `/product/app/MIUIgreenguard` | 绿色守护类 |
| MSA（位置随版本，存在的删） | `system_ext/app/MSA`、`system_ext/priv-app/MSA`、`system_ext/app/com.miui.msa`、`system_ext/priv-app/com.miui.msa`、`product/app/MSA`、`product/priv-app/MSA` | 对应 `/system_ext/...`、`/product/...` | 广告 SDK，MSA 毒瘤 |
| MiniGameService | `product/priv-app/MiniGameService` | `/product/priv-app/MiniGameService` | 小游戏服务 |
| MIUIGameCenter | `product/data-app/MIUIGameCenter` | `/product/data-app/MIUIGameCenter` | 游戏中心 |
| MIUIYoupin | `product/data-app/MIUIYoupin` | `/product/data-app/MIUIYoupin` | 有品商城 |
| MiShop | `product/data-app/MiShop` | `/product/data-app/MiShop` | 小米商城 |
| MIService | `product/data-app/MIService` | `/product/data-app/MIService` | 小米服务/广告推送 |
| MIUIDuokanReader | `product/data-app/MIUIDuokanReader` | `/product/data-app/MIUIDuokanReader` | 多看阅读 |
| MIUIEmail | `product/data-app/MIUIEmail` | `/product/data-app/MIUIEmail` | 邮件（可用第三方邮箱） |
| MIUIVirtualSim | `product/data-app/MIUIVirtualSim` | `/product/data-app/MIUIVirtualSim` | 一元流量/虚拟 SIM |
| OS2VipAccount | `product/data-app/OS2VipAccount` | `/product/data-app/OS2VipAccount` | 会员账号体系 |
| MIGalleryLockscreen | `product/data-app/MIGalleryLockscreen` | `/product/data-app/MIGalleryLockscreen` | 锁屏画报 |
| MIUIBrowser | `product/priv-app/MIUIBrowser`、`product/app/MIUIBrowser` | `/product/priv-app/MIUIBrowser` 等 | 官方浏览器（Via 替换时会自动删） |
| MIUISecurityInputMethod | `product/app/MIUISecurityInputMethod` | `/product/app/MIUISecurityInputMethod` | 安全输入法（若用它就留着） |
| SogouIME | `product/app/SogouIME` | `/product/app/SogouIME` | 搜狗输入法小米版 |
| BaiduIME | `product/data-app/BaiduIME` | `/product/data-app/BaiduIME` | 百度输入法小米版 |
| iFlytekIME | `product/data-app/iFlytekIME` | `/product/data-app/iFlytekIME` | 讯飞输入法小米版 |

## B 档：可选（看个人需求）

| 应用/目录 | images 相对路径 | 设备路径 | 说明 |
|---|---|---|---|
| Health | `product/data-app/Health` | `/product/data-app/Health` | 小米健康 |
| MIUIMusicT | `product/data-app/MIUIMusicT` | `/product/data-app/MIUIMusicT` | 小米音乐 |
| MIUIVideo | `product/data-app/MIUIVideo` | `/product/data-app/MIUIVideo` | 小米视频 |
| MIUIHuanji | `product/data-app/MIUIHuanji` | `/product/data-app/MIUIHuanji` | 换机（要换机备份就留着） |
| SmartHome | `product/data-app/SmartHome` | `/product/data-app/SmartHome` | 米家（用米家就留着） |
| MIUIXiaoAiSpeechEngine | `product/data-app/MIUIXiaoAiSpeechEngine` | `/product/data-app/MIUIXiaoAiSpeechEngine` | 小爱语音引擎（用小爱就留着） |
| MIpay | `product/data-app/MIpay` | `/product/data-app/MIpay` | 小米支付（用钱包/公交卡/NFC 门禁就留着） |
| MIUINewHome_Removable | `product/data-app/MIUINewHome_Removable` | `/product/data-app/MIUINewHome_Removable` | 新版桌面可卸载包（不确定就留着） |

## C 档：不要删（系统运行 / 官改依赖）

- **Settings**：`Settings.apk`（设置/附加功能入口；APK 补丁目标）
- **SystemUI**：`SystemUI.apk`（状态栏/通知；APK 补丁目标）
- **MiuiHome**：桌面（堆叠桌面/隐藏手势线等目标）
- **MIUISecurityCenter**（手机管家）：温度/电池/狂暴引擎等魔改目标
- **MIUIPackageInstaller**（应用包管理组件）：去广告目标
- **ThemeManager / MIUI 主题壁纸、智能助理**：主题破解目标
- **Mms**（短信）：验证码自动复制目标
- **Joyose / 电量和性能**：性能/热管理（作者只去云控，不删 App）
- **MiuiCamera**：官方相机（保持原版，勿删）
- 账号/推送/安全核心类：`XiaomiAccount`、`MiPush`、`SecurityCore`、`PermissionController`，以及所有 `framework-res.apk` 相关

## 同步到构建

`files/apps_remove.txt` 已放 A 档全部（B 档以注释形式列出，按需去掉 `#`）。
删完建议先跑一次 CI 构建，再看日志确认哪些路径确实存在；首次测试建议线刷并清数据。
