# files/apks

- `Via.apk`：已内置的静态 Via 7.7.0 浏览器（用户提供，md5 5eebf2c33fc440867cdcc36e900da58a）。
  `make.sh` 会删掉官方浏览器（MIUIBrowser），把 Via 预装到 `product/app/Via/Via.apk`。
- 如果把 `Via.apk` 删掉且 `config.sh` 里 `VIA_AUTO=1`，构建时会自动从官网（viayoo.com →
  sj.qq.com 应用宝页面）解析最新版 APK 下载并校验 MD5（`via_fetch.py`）。

其他需要静态修改的 APK 不要放这里，去 `apk_patch/patches/<名字>/`（apktool 修改，不签名）；
单纯的整文件替换可放 `files/common/`。
