#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把桌面版仓库的数据与素材同步到 Flutter 工程。

桌面版仓库是数据与素材的**唯一来源**，手机版不手工维护第二份：
  - agents.json          -> assets/data/agents.json（立绘路径改写为 .webp）
  - 头像 PNG（30 张）     -> assets/avatars/（原样复制）
  - 立绘 PNG（30 张）     -> assets/splashes/（转 WebP，质量 85，保留透明通道）

用法：
  python scripts/sync-assets.py            # 同步
  python scripts/sync-assets.py --check    # 只校验，不写入
"""

from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

from PIL import Image

MOBILE_ROOT = Path(__file__).resolve().parent.parent
# mobile/ 是桌面版仓库的子目录，因此仓库根目录就是 MOBILE_ROOT 的上一级
DESKTOP_ROOT = MOBILE_ROOT.parent

SRC_DATA = DESKTOP_ROOT / "src" / "renderer" / "src" / "data" / "agents.json"
SRC_AVATARS = DESKTOP_ROOT / "src" / "renderer" / "public" / "assets" / "avatars"
SRC_SPLASHES = DESKTOP_ROOT / "src" / "renderer" / "public" / "assets" / "splashes"

DST_DATA = MOBILE_ROOT / "assets" / "data" / "agents.json"
DST_AVATARS = MOBILE_ROOT / "assets" / "avatars"
DST_SPLASHES = MOBILE_ROOT / "assets" / "splashes"

WEBP_QUALITY = 85
EXPECTED_COUNT = 30


def fail(msg: str) -> None:
    print(f"[sync-assets] 错误：{msg}")
    sys.exit(1)


def sync() -> dict:
    if not SRC_DATA.exists():
        fail(f"找不到桌面版数据文件：{SRC_DATA}")
    if not SRC_AVATARS.is_dir() or not SRC_SPLASHES.is_dir():
        fail("找不到桌面版素材目录")

    data = json.loads(SRC_DATA.read_text(encoding="utf-8"))
    agents = data.get("agents", [])
    if len(agents) != EXPECTED_COUNT:
        fail(f"特工数量异常：{len(agents)}（期望 {EXPECTED_COUNT}）")

    DST_AVATARS.mkdir(parents=True, exist_ok=True)
    DST_SPLASHES.mkdir(parents=True, exist_ok=True)
    DST_DATA.parent.mkdir(parents=True, exist_ok=True)

    report = {"avatars": 0, "splashes": 0, "splash_bytes_before": 0, "splash_bytes_after": 0}

    for agent in agents:
        aid = agent["id"]

        # 头像：原样复制
        src_avatar = SRC_AVATARS / f"{aid}.png"
        if not src_avatar.exists():
            fail(f"缺少头像：{src_avatar}")
        shutil.copy2(src_avatar, DST_AVATARS / f"{aid}.png")
        report["avatars"] += 1

        # 立绘：转 WebP（保留透明通道）
        src_splash = SRC_SPLASHES / f"{aid}.png"
        if not src_splash.exists():
            fail(f"缺少立绘：{src_splash}")
        dst_splash = DST_SPLASHES / f"{aid}.webp"
        report["splash_bytes_before"] += src_splash.stat().st_size
        with Image.open(src_splash) as im:
            im.save(dst_splash, format="WEBP", quality=WEBP_QUALITY, method=6)
        report["splash_bytes_after"] += dst_splash.stat().st_size
        report["splashes"] += 1

        # 路径改写为 Flutter 端实际文件名
        agent["splash"] = f"assets/splashes/{aid}.webp"

    DST_DATA.write_text(
        json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    return report


def check() -> None:
    """校验：数据文件里的每个资源路径都必须真实存在。"""
    if not DST_DATA.exists():
        fail(f"缺少 {DST_DATA}，请先运行同步")
    data = json.loads(DST_DATA.read_text(encoding="utf-8"))
    agents = data.get("agents", [])
    if len(agents) != EXPECTED_COUNT:
        fail(f"特工数量异常：{len(agents)}（期望 {EXPECTED_COUNT}）")

    missing = []
    for agent in agents:
        for key in ("avatar", "splash"):
            path = MOBILE_ROOT / agent[key]
            if not path.exists():
                missing.append(str(path))
    if missing:
        fail("以下资源缺失：\n  " + "\n  ".join(missing))

    avatars = len(list(DST_AVATARS.glob("*.png")))
    splashes = len(list(DST_SPLASHES.glob("*.webp")))
    print(f"[sync-assets] 校验通过：{len(agents)} 位特工，{avatars} 张头像，{splashes} 张立绘")


def main() -> None:
    if "--check" in sys.argv:
        check()
        return

    report = sync()
    before_mb = report["splash_bytes_before"] / 1048576
    after_mb = report["splash_bytes_after"] / 1048576
    print(
        f"[sync-assets] 完成：头像 {report['avatars']} 张，"
        f"立绘 {report['splashes']} 张（{before_mb:.1f} MB -> {after_mb:.1f} MB）"
    )
    check()


if __name__ == "__main__":
    main()
