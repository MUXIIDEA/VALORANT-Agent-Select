# -*- coding: utf-8 -*-
"""
从 valorant-api.com 拉取 30 位特工数据与官方素材，本地化到 src/renderer/public/assets，
并生成 src/renderer/src/data/agents.json（新增英雄只需重跑本脚本，无需改代码）。

用法：  python scripts/fetch-assets.py            # 增量下载，已存在则跳过
       python scripts/fetch-assets.py --refresh  # 强制重新下载全部素材
"""
import io
import json
import re
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parent.parent
CACHE = ROOT / "scripts" / "cache"
ASSETS = ROOT / "src" / "renderer" / "public" / "assets"
OUT_JSON = ROOT / "src" / "renderer" / "src" / "data" / "agents.json"

API = "https://valorant-api.com/v1/agents?isPlayableCharacter=true&language={lang}"
UA = {"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) valorant-agent-picker/1.0"}

ROLE_MAP = {
    "决斗": ("duelist", "DUELIST"),
    "先锋": ("initiator", "INITIATOR"),
    "控场": ("controller", "CONTROLLER"),
    "哨卫": ("sentinel", "SENTINEL"),
}
ROLE_FALLBACK = {
    "Duelist": ("duelist", "DUELIST"),
    "Initiator": ("initiator", "INITIATOR"),
    "Controller": ("controller", "CONTROLLER"),
    "Sentinel": ("sentinel", "SENTINEL"),
}

AVATAR_MAX = 256        # 转盘头像边长上限
SPLASH_MAX = 1100       # 立绘最长边上限
BG_WIDTH = 1280         # 结果区背景宽度（仅 --with-bg 时下载，官方背景为灰度遮罩，默认不用）
NEW_SINCE = "2025-01-01"  # 该日期之后上线的特工标记为「新特工」
WITH_BG = "--with-bg" in sys.argv


def http_get(url: str, timeout: int = 60) -> bytes:
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read()


def load_agents(lang: str):
    cache_file = CACHE / f"agents_raw_{lang}.json"
    if cache_file.exists() and "--refresh" not in sys.argv:
        return json.loads(cache_file.read_text(encoding="utf-8"))["data"]
    raw = http_get(API.format(lang=lang))
    CACHE.mkdir(parents=True, exist_ok=True)
    cache_file.write_bytes(raw)
    return json.loads(raw.decode("utf-8"))["data"]


def slugify(name: str) -> str:
    return re.sub(r"[^a-z0-9]", "", name.lower())


def save_png(img: Image.Image, path: Path, max_side: int):
    img = img.convert("RGBA")
    if max(img.size) > max_side:
        ratio = max_side / max(img.size)
        img = img.resize(
            (max(1, round(img.width * ratio)), max(1, round(img.height * ratio))),
            Image.LANCZOS,
        )
    img.save(path, format="PNG", optimize=True)


def save_jpg(img: Image.Image, path: Path, width: int):
    img = img.convert("RGB")
    if img.width > width:
        ratio = width / img.width
        img = img.resize((width, max(1, round(img.height * ratio))), Image.LANCZOS)
    img.save(path, format="JPEG", quality=82, optimize=True, progressive=True)


def fetch_one(task):
    raw, agent, force = task
    aid = agent["id"]
    report = {"id": aid, "ok": True, "notes": []}
    jobs = [
        ("avatar", raw.get("displayIcon"), ASSETS / "avatars" / f"{aid}.png", "png", AVATAR_MAX),
        ("splash", raw.get("fullPortrait"), ASSETS / "splashes" / f"{aid}.png", "png", SPLASH_MAX),
    ]
    if WITH_BG:
        jobs.append(("bg", raw.get("background"), ASSETS / "bg" / f"{aid}.jpg", "jpg", BG_WIDTH))
    for kind, url, path, fmt, limit in jobs:
        if not url:
            report["notes"].append(f"{kind}: 无素材地址")
            continue
        if path.exists() and not force:
            continue
        try:
            data = http_get(url)
            img = Image.open(io.BytesIO(data))
            img.load()
            if kind == "splash" and raw.get("isFullPortraitRightFacing"):
                # 统一朝向：让所有立绘都面向左侧（朝向转盘一侧）
                img = ImageOps.mirror(img)
            if fmt == "png":
                save_png(img, path, limit)
            else:
                save_jpg(img, path, limit)
        except Exception as exc:  # noqa: BLE001
            report["ok"] = False
            report["notes"].append(f"{kind}: {exc}")
    return report


def main():
    zh = load_agents("zh-CN")
    en = load_agents("en-US")
    en_by_uuid = {a["uuid"]: a for a in en}

    agents = []
    raw_by_id = {}
    for a in zh:
        en_agent = en_by_uuid.get(a["uuid"], {})
        name_en = (en_agent.get("displayName") or a.get("developerName") or "UNKNOWN").upper()
        role_zh = (a.get("role") or {}).get("displayName", "")
        role = ROLE_MAP.get(role_zh) or ROLE_FALLBACK.get(
            (en_agent.get("role") or {}).get("displayName", ""), ("duelist", "DUELIST")
        )
        aid = slugify(name_en)
        raw_by_id[aid] = a
        release = (a.get("releaseDate") or "")[:10]
        tags = []
        if release and release >= NEW_SINCE:
            tags.append("new")
        agent_entry = {
            "id": aid,
            "nameZh": a["displayName"],
            "nameEn": name_en,
            "role": role[0],
            "roleZh": role_zh or role[0],
            "roleEn": role[1],
            "avatar": f"assets/avatars/{aid}.png",
            "splash": f"assets/splashes/{aid}.png",
            "accent": [
                "#" + (a.get("backgroundGradientColors") or ["0f1923ff"])[0][:6],
                "#" + (a.get("backgroundGradientColors") or ["0f1923ff"])[1][:6],
            ],
            "releaseDate": release,
            "tags": tags,
            "description": (a.get("description") or "").strip(),
        }
        if WITH_BG:
            agent_entry["background"] = f"assets/bg/{aid}.jpg"
        agents.append(agent_entry)

    ids = [x["id"] for x in agents]
    if len(set(ids)) != len(ids):
        raise SystemExit(f"id 冲突: {ids}")

    force = "--refresh" in sys.argv
    with ThreadPoolExecutor(max_workers=8) as pool:
        results = list(
            pool.map(fetch_one, [(raw_by_id[ag["id"]], ag, force) for ag in agents])
        )

    failed = [r for r in results if not r["ok"]]
    OUT_JSON.parent.mkdir(parents=True, exist_ok=True)
    OUT_JSON.write_text(
        json.dumps(
            {
                "version": "2026.12",
                "source": "https://valorant-api.com (Riot Games 官方公开素材)",
                "roles": [
                    {"id": "duelist", "nameZh": "决斗", "nameEn": "DUELIST"},
                    {"id": "initiator", "nameZh": "先锋", "nameEn": "INITIATOR"},
                    {"id": "controller", "nameZh": "控场", "nameEn": "CONTROLLER"},
                    {"id": "sentinel", "nameZh": "哨卫", "nameEn": "SENTINEL"},
                ],
                "agents": agents,
            },
            ensure_ascii=False,
            indent=2,
        ),
        encoding="utf-8",
    )

    total = 0
    for p in ASSETS.rglob("*"):
        if p.is_file():
            total += p.stat().st_size
    print(f"特工数: {len(agents)}  素材总体积: {total / 1024 / 1024:.1f} MB")
    print(f"数据文件: {OUT_JSON}")
    for r in failed:
        print("!! 失败:", r["id"], r["notes"])
    if failed:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
