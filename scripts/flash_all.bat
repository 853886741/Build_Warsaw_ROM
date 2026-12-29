@echo off
REM 在已解锁 bootloader 的机上刷入构建产物（Windows 版）
cd /d %~dp0
where fastboot >nul 2>nul || (echo 缺少 fastboot，请安装 platform-tools & pause & exit /b 1)

if exist images\super.img.zst (
  echo 解压 super.img.zst...
  zstd -d -f images\super.img.zst -o super.img
  set SUPER_IMG=super.img
) else if exist images\super.img (
  set SUPER_IMG=images\super.img
) else (
  echo 找不到 super.img
  pause & exit /b 1
)

fastboot flash super %SUPER_IMG%
for %%p in (vbmeta vbmeta_system boot init_boot vendor_boot dtbo pvmfw recovery) do (
  if exist images\%%p.img (
    echo fastboot flash %%p
    fastboot flash %%p images\%%p.img
  )
)
fastboot reboot
pause
