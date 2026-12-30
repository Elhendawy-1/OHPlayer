#!/usr/bin/env python3
"""Synchronize README.md, docs/index.html, update.json, and docs/update.json
with the latest published GitHub release (or pubspec.yaml as fallback).

Pure Python 3 standard library — safe to run identically on Linux CI and Windows.
"""

from __future__ import annotations

import argparse
import json
import re
from pathlib import Path
from typing import Any

REPO = "Elhendawy-1/OHPlayer"
TAG_BASE = f"https://github.com/{REPO}/releases/download"


def read_pubspec_version(pubspec_path: Path) -> str:
    text = pubspec_path.read_text(encoding="utf-8")
    m = re.search(r"(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)", text)
    if not m:
        raise ValueError(f"Could not parse version from {pubspec_path}")
    return m.group(1)


def fmt_mb(size_bytes: int | None) -> str:
    if not size_bytes or size_bytes <= 0:
        return "Direct APK"
    return f"{size_bytes / (1024 * 1024):.1f} MB"


def replace_inline_block(text: str, name: str, new_body: str) -> str:
    pattern = re.compile(
        rf"(<!--\s*{re.escape(name)}:START\s*-->).*?(<!--\s*{re.escape(name)}:END\s*-->)",
        re.DOTALL,
    )
    replacement = rf"\1{new_body}\2"
    updated, count = pattern.subn(replacement, text, count=1)
    if count == 0:
        return text
    return updated


def build_readme_meta(tag: str, size: str, published_date: str) -> str:
    date_part = f" · {published_date}" if published_date else ""
    return f"<strong>OH Player {tag}</strong> · {size}{date_part}"


def update_json_feed(path: Path, version: str, tag: str, digest: str | None) -> bool:
    if not path.exists():
        return False
    data: dict[str, Any] = json.loads(path.read_text(encoding="utf-8"))
    original = json.dumps(data, ensure_ascii=False, indent=2)

    if data.get("version") != version:
        data["notesEn"] = "Playback and interface improvements."
        data["notesAr"] = "تحسينات في التشغيل والواجهة."
    if version == "4.4.0":
        data["notesEn"] = "Pro Audio Library (Artists, Albums, Genres, Smart Playlists & Multi-Queues), Spotify-style Live Lyrics with tap-to-seek and hideable cover overlay, Tag Editor+, Waveform Audio Cutter, and Home Screen Audio Widget."
        data["notesAr"] = "مكتبة صوت احترافية (الفنانون، الألبومات، التصنيفات، القوائم الذكية، وقوائم الانتظار المتعددة)، كلمات متزامنة مباشرة بأسلوب سبوتيفاي مع خيار الإخفاء عن الغلاف، محرر الوسوم+، قص الصوت بالموجات، وويدجت الصوت للشاشة الرئيسية."
    elif version == "4.3.0":
        data["notesEn"] = "Instant Continue Watching on exit, a persistent Global Audio Mini-Player across all main tabs, and a faster multi-connection Range update downloader with a Download in Browser option."
        data["notesAr"] = "ظهور فوري للفيديو في متابعة المشاهدة عند الخروج، شريط صوتيات مصغّر دائم فوق شريط التنقل في كل التبويبات الرئيسية، وتنزيل تحديثات أسرع متعدد المسارات مع خيار التنزيل عبر المتصفح."
    elif version == "4.2.0":
        data["notesEn"] = "A cleaner video screen, smarter silence skipping, reorganized settings and 10-second mini-player controls. Transcription and speech search have been removed. One APK for all supported devices."
        data["notesAr"] = "شاشة فيديو أوضح، وتخطي صمت أذكى، وإعدادات مرتبة، وتقديم وترجيع ١٠ ثوانٍ في المشغّل المصغر. أزلنا التفريغ والبحث داخل الكلام. ملف تثبيت واحد لكل الأجهزة المدعومة."
    if digest and re.fullmatch(r"sha256:[a-fA-F0-9]{64}", digest):
        data["universalSha256"] = digest.split(":")[1].lower()
    elif data.get("version") != version:
        data.pop("universalSha256", None)
    data["version"] = version
    data["titleEn"] = f"OH Player {tag}"
    data["titleAr"] = f"تحديث OH Player {tag}"
    data.pop("arm64Url", None)
    data.pop("arm64Sha256", None)
    data["universalUrl"] = f"{TAG_BASE}/{tag}/OH-Player-Universal.apk"

    updated = json.dumps(data, ensure_ascii=False, indent=2)
    if updated == original:
        return False
    path.write_text(updated + "\n", encoding="utf-8")
    return True


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--release-json", type=Path, default=None)
    args = parser.parse_args()

    root = Path(__file__).resolve().parent.parent
    version = read_pubspec_version(root / "pubspec.yaml")
    tag = f"v{version}"
    published_date = ""
    universal_bytes: int | None = None
    digest = None

    if args.release_json and args.release_json.exists():
        raw = args.release_json.read_text(encoding="utf-8").strip()
        if raw:
            rel = json.loads(raw)
            rel_tag = str(rel.get("tag_name") or "").strip()
            if rel_tag:
                tag = rel_tag
                version = rel_tag.lstrip("v")
            pub = str(rel.get("published_at") or "").strip()
            if len(pub) >= 10:
                published_date = pub[:10]
            for asset in rel.get("assets", []):
                name = str(asset.get("name") or "")
                size = asset.get("size")
                if name == "OH-Player-Universal.apk" and isinstance(size, int):
                    universal_bytes = size
                    digest = asset.get("digest")

    universal_size = fmt_mb(universal_bytes)

    changed: list[str] = []

    # 1. README.md
    readme_path = root / "README.md"
    if readme_path.exists():
        src = readme_path.read_text(encoding="utf-8")
        dst = replace_inline_block(
            src,
            "AUTO-RELEASE-META",
            build_readme_meta(tag, universal_size, published_date),
        )
        if digest and re.fullmatch(r"sha256:[a-fA-F0-9]{64}", digest):
            sha_hex = digest.split(":")[1].lower()
            dst = replace_inline_block(
                dst,
                "AUTO-RELEASE-SHA256",
                f"<code>{sha_hex}</code> ({tag})",
            )
        if dst != src:
            readme_path.write_text(dst, encoding="utf-8")
            changed.append("README.md")

    # 2. docs/index.html
    index_path = root / "docs" / "index.html"
    if index_path.exists():
        src = index_path.read_text(encoding="utf-8")
        dst = replace_inline_block(
            src,
            "AUTO-VERSION",
            f'<span class="pill accent" id="version-pill"><bdi dir="ltr">{tag}</bdi></span>',
        )
        meta_parts = [f"<strong>{tag}</strong>"]
        if published_date:
            meta_parts.append(published_date)
        if universal_bytes:
            meta_parts.append(f"Universal: {universal_size}")
        dst = replace_inline_block(
            dst,
            "AUTO-APK-META",
            " · ".join(meta_parts),
        )
        if dst != src:
            index_path.write_text(dst, encoding="utf-8")
            changed.append("docs/index.html")

    # 3. update.json & docs/update.json
    for feed in (root / "update.json", root / "docs" / "update.json"):
        if update_json_feed(feed, version, tag, digest):
            changed.append(str(feed.relative_to(root)))

    print(
        f"Synced release docs for {tag} (universal={universal_size}, "
        f"date={published_date or 'n/a'}). Changed: {changed or 'none'}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
