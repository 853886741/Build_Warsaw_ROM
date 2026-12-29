#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""自动获取 REDMI K90 Ultra / REDMI K100（同代号 warsaw）最新稳定版完整 OTA 直链。

数据源：xmfirmwareupdater.com
  1) RSS:   https://xmfirmwareupdater.com/rss/updates/warsaw.xml
  2) 详情页: https://xmfirmwareupdater.com/hyperos/warsaw/stable/<版本>/ → /go/ 下载跳转
  3) /go/ 302 跳转到 dl.xmfirmwareupdater.com/#<base64url(json)>，json 里有真实直链

用法：
  python3 ota_fetch.py --device k90u --env-file ota.env [--json-out ota.json]
  python3 ota_fetch.py --device k100 --allow-k100
输出（env 文件）：
  ota_url=...
  ota_version=OS4.0.100.1.XHPCNXM
  ota_device=K90U | K100
  ota_source_label=Redmi K90 Ultra (China)
  ota_warning=（K100 回退时非空）
  ota_file_name=warsaw-ota_full-....zip
  ota_md5=...
  ota_release_tag=OS4.0.100.1.XHPCNXM-k100
"""
import argparse
import base64
import json
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

BASE = "https://xmfirmwareupdater.com"
UA = {
    "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
                  "(KHTML, like Gecko) Chrome/120.0 Safari/537.36"
}
CODENAME = "warsaw"
RSS_URL = f"{BASE}/rss/updates/{CODENAME}.xml"


def http_get(url, timeout=60):
    req = urllib.request.Request(url, headers=UA)
    return urllib.request.urlopen(req, timeout=timeout).read()


def http_get_text(url, timeout=60):
    return http_get(url, timeout).decode("utf-8", "replace")


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def resolve_redirect(url, timeout=60):
    """返回第一次 302 的 Location（不跟随）。"""
    opener = urllib.request.build_opener(NoRedirect)
    req = urllib.request.Request(url, headers=UA)
    try:
        r = opener.open(req, timeout=timeout)
        return r.headers.get("Location")
    except urllib.error.HTTPError as e:
        if e.code in (301, 302, 303, 307, 308):
            return e.headers.get("Location")
        raise


def dev_label_from_title(title):
    """从 'Redmi K90 Ultra (China) - OS...' / 'Redmi K100 (China) - OS...' 判断机型标签。"""
    if "K100" in title and "K90 Ultra" not in title:
        return "K100"
    if "K90 Ultra" in title:
        return "K90U"
    return "UNKNOWN"


def parse_rss():
    xml = http_get(RSS_URL).decode("utf-8", "replace")
    root = ET.fromstring(xml)
    items = []
    for it in root.iter("item"):
        title = (it.findtext("title") or "").strip()
        link = (it.findtext("link") or "").strip()
        desc = (it.findtext("description") or "")
        date = (it.findtext("pubDate") or "").strip()
        if not title or not link:
            continue
        m = re.search(r'-\s*(OS[0-9][0-9A-Za-z.]*)$', title)
        version = m.group(1) if m else ""
        if not version:
            continue
        # 只要带 Recovery（完整 OTA zip，内含 payload.bin）的条目；排除增量
        has_recovery = "Recovery" in desc
        if not has_recovery:
            continue
        if "demo" in title.lower() or "Retail" in title:
            continue
        items.append({
            "title": title,
            "link": link,
            "version": version,
            "date": date,
            "device": dev_label_from_title(title),
            "region": "China" if "China" in title else ("Global" if "Global" in title else "?"),
            "desc": desc,
        })
    return items


def version_key(v):
    nums = re.findall(r"\d+", v)
    return tuple(int(x) for x in nums) if nums else (0,)


def pick(items, device, allow_k100):
    """优先选目标机型；device=k90u 时若没有 K90U 才允许回退到 K100。"""
    def non_demo(xs):
        return [x for x in xs if "demo" not in x["title"].lower()]

    k90 = non_demo([x for x in items if x["device"] == "K90U"])
    k100 = non_demo([x for x in items if x["device"] == "K100"])

    if device == "k90u":
        if k90:
            return max(k90, key=lambda x: (version_key(x["version"]), x["date"])), ""
        if allow_k100 and k100:
            x = max(k100, key=lambda x: (version_key(x["version"]), x["date"]))
            return x, ("⚠️ 注意：本次使用的是 K100 固件（代号 warsaw，与 K90U 同源）"
                       "，不是 K90U 专属版本。")
    elif device == "k100":
        if k100:
            return max(k100, key=lambda x: (version_key(x["version"]), x["date"])), ""
        if k90:
            x = max(k90, key=lambda x: (version_key(x["version"]), x["date"]))
            return x, ("⚠️ 注意：本次使用的是 K90 Ultra 固件（代号 warsaw，与 K100 同源）"
                       "，不是 K100 专属版本。")
    else:  # warsaw 任意
        allx = k90 + k100
        if allx:
            return max(allx, key=lambda x: (version_key(x["version"]), x["date"])), ""
    return None, ""


def find_go_link(detail_html):
    """在详情页的 Download Files 里找到 recovery 类型的 /go/ 跳转链接。"""
    # 所有 /go/ 链接及其包裹的文本（sr-only 里写着 recovery/fastboot）
    cands = []
    for m in re.finditer(r'<a\b[^>]*href="(/go/[^"]+)"[^>]*>(.*?)</a>', detail_html, re.S):
        href, inner = m.group(1), m.group(2)
        text = re.sub(r"<[^>]+>", " ", inner)
        text = re.sub(r"\s+", " ", text).strip().lower()
        if "recovery" in text:
            cands.append(href)
    if not cands:
        # 退而求其次：Download Files 区间内第一个 /go/ 链接
        i = detail_html.find("Download Files")
        if i >= 0:
            seg = detail_html[i:i + 30000]
            m = re.search(r'href="(/go/[^"]+)"', seg)
            if m:
                cands.append(m.group(1))
    return cands[0] if cands else None


def decode_final_url(location):
    """解析 dl.xmfirmwareupdater.com/#<base64> 里的真实文件直链。"""
    if "#" not in location:
        return location, {}
    frag = location.split("#", 1)[1].strip()
    # 片段形如 <base64url(json)>.<签名>，取第一段
    frag = frag.split(".")[0]
    pad = "=" * (-len(frag) % 4)
    raw = base64.urlsafe_b64decode(frag + pad)
    meta = json.loads(raw.decode("utf-8", "replace"))
    urls = meta.get("u") or []
    if not urls:
        return location, meta
    # 优先官方 cdnorg / bn.d.miui.com
    urls_sorted = sorted(urls, key=lambda u: (0 if "miui.com" in u else 1))
    return urls_sorted[0], meta


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--device", default="k90u", choices=["k90u", "k100", "warsaw"])
    ap.add_argument("--allow-k100", action="store_true", default=False,
                    help="k90u 无固件时允许回退 K100（会加警告标注）")
    ap.add_argument("--env-file", default="")
    ap.add_argument("--json-out", default="")
    args = ap.parse_args()

    try:
        items = parse_rss()
    except Exception as e:
        print(f"[!] RSS 获取失败: {e}", file=sys.stderr)
        sys.exit(1)

    if not items:
        print("[!] RSS 中没有可用条目（可能页面结构变化）", file=sys.stderr)
        sys.exit(1)

    picked, warning = pick(items, args.device, args.allow_k100)
    if not picked:
        print(f"[!] 没有找到 {args.device} 对应的完整 OTA；K100 回退={args.allow_k100}",
              file=sys.stderr)
        sys.exit(1)

    detail_url = picked["link"]
    if not detail_url.startswith("http"):
        detail_url = BASE + detail_url
    detail_html = http_get_text(detail_url)
    go_link = find_go_link(detail_html)
    if not go_link:
        print(f"[!] 详情页里没找到 recovery 下载跳转: {detail_url}", file=sys.stderr)
        sys.exit(1)

    loc = resolve_redirect(BASE + go_link if go_link.startswith("/") else go_link)
    final_url, meta = decode_final_url(loc)

    md5 = meta.get("m") or ""
    file_name = meta.get("f") or os_basename(final_url)
    label = picked["device"]
    tag = picked["version"] + ("-k100" if label == "K100" else "")

    result = {
        "ota_url": final_url,
        "ota_version": picked["version"],
        "ota_device": label,
        "ota_source_label": picked["title"],
        "ota_warning": warning,
        "ota_file_name": file_name,
        "ota_md5": md5,
        "ota_release_tag": tag,
        "ota_detail_page": detail_url,
    }
    for k, v in result.items():
        print(f"{k}: {v}")

    if args.env_file:
        with open(args.env_file, "w", encoding="utf-8") as f:
            for k, v in result.items():
                # 去掉换行，避免破坏 GITHUB_OUTPUT
                f.write(f"{k}={str(v).replace(chr(10), ' ')}\n")
    if args.json_out:
        with open(args.json_out, "w", encoding="utf-8") as f:
            json.dump(result, f, ensure_ascii=False, indent=2)


def os_basename(u):
    return urllib.parse.urlparse(u).path.rsplit("/", 1)[-1]


if __name__ == "__main__":
    main()
