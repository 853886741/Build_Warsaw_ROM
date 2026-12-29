#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""自动获取 Via 浏览器最新版 APK 并下载到指定位置。

官网 https://viayoo.com/ 现在会跳转到应用宝（腾讯应用商店）的 Via 页面：
  https://sj.qq.com/appdetail/mark.via
直接抓 sj 页面是 JS 渲染，拿不到数据；但腾讯的简单页
  https://a.app.qq.com/o/simple.jsp?pkgname=mark.via
是服务端渲染的，里面有 appDetail JSON：
  "versionName":"7.7.0","apkUrl":"http://imtt.dd.qq.com/....apk?fsname=mark.via_7.7.0.apk"
  ... "apkMd5":"D2CAD..."
本脚本解析它，下载 APK，校验 md5（如有），并写出 env 文件。

用法：
  python3 via_fetch.py --out files/apks/Via.apk --env-file via.env
"""
import argparse
import hashlib
import re
import sys
import urllib.request

UA = {
    "User-Agent": "Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 "
                  "(KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36"
}
PAGE = "https://a.app.qq.com/o/simple.jsp?pkgname=mark.via"


def http_get(url, timeout=60, headers=None):
    h = dict(UA)
    if headers:
        h.update(headers)
    return urllib.request.urlopen(urllib.request.Request(url, headers=h), timeout=timeout)


def fetch_meta():
    html = http_get(PAGE).read().decode("utf-8", "replace")
    ver = re.search(r'"versionName"\s*:\s*"([0-9][0-9A-Za-z._-]*)"', html)
    url = re.search(r'"apkUrl"\s*:\s*"(https?://[^"]+\.apk[^"]*)"', html)
    md5 = re.search(r'"apkMd5"\s*:\s*"([0-9A-Fa-f]{32})"', html)
    name = re.search(r'"name"\s*:\s*"([^"]+)"', html)
    if not url:
        raise RuntimeError("应用宝简单页里未找到 apkUrl（页面结构可能变化）")
    apk_url = url.group(1).replace("&amp;", "&")
    # 尽量用 https
    https_url = re.sub(r"^http://", "https://", apk_url)
    try:
        r = http_get(https_url, headers={"Range": "bytes=0-0"})
        r.read()
        apk_url = https_url
    except Exception:
        pass
    return {
        "version": ver.group(1) if ver else "",
        "url": apk_url,
        "md5": (md5.group(1).lower() if md5 else ""),
        "name": name.group(1) if name else "Via",
    }


def download(url, out):
    tmp = out + ".tmp"
    r = http_get(url, timeout=180)
    md5 = hashlib.md5()
    total = int(r.headers.get("Content-Length") or 0)
    got = 0
    with open(tmp, "wb") as f:
        while True:
            chunk = r.read(256 * 1024)
            if not chunk:
                break
            f.write(chunk)
            md5.update(chunk)
            got += len(chunk)
            if total:
                print(f"\r[Via] {got/1048576:.1f}/{total/1048576:.1f} MB", end="", flush=True)
    print()
    import os
    os.replace(tmp, out)
    return md5.hexdigest(), got


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="files/apks/Via.apk")
    ap.add_argument("--env-file", default="")
    ap.add_argument("--meta-only", action="store_true")
    args = ap.parse_args()

    meta = fetch_meta()
    print(f"[Via] 最新版本: {meta['version']}  md5={meta['md5']}  url={meta['url']}")
    if args.meta_only:
        return

    got_md5, size = download(meta["url"], args.out)
    if meta["md5"] and got_md5.lower() != meta["md5"]:
        print(f"[!] MD5 不匹配: 期望 {meta['md5']} 实际 {got_md5}", file=sys.stderr)
        sys.exit(1)
    print(f"[Via] 已下载 {args.out} ({size/1048576:.2f} MB)")

    if args.env_file:
        with open(args.env_file, "w", encoding="utf-8") as f:
            f.write(f"via_version={meta['version']}\n")
            f.write(f"via_url={meta['url']}\n")
            f.write(f"via_md5={got_md5}\n")


if __name__ == "__main__":
    main()
