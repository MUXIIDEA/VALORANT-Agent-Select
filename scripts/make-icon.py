# -*- coding: utf-8 -*-
"""生成应用图标 build/icon.ico（红色圆 + 白色 V 标），纯 Pillow 绘制，不依赖外部素材。"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "build" / "icon.ico"


def draw_icon(size: int) -> Image.Image:
    scale = 4
    s = size * scale
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # 深色底板 + 红色圆
    pad = int(s * 0.04)
    d.rounded_rectangle([pad, pad, s - pad, s - pad], radius=int(s * 0.22), fill=(11, 20, 32, 255))
    d.ellipse([s * 0.1, s * 0.1, s * 0.9, s * 0.9], fill=(255, 70, 85, 255))

    # 白色 V 标（自绘几何造型）
    v = [
        (0.24, 0.32),
        (0.38, 0.32),
        (0.50, 0.58),
        (0.62, 0.32),
        (0.76, 0.32),
        (0.56, 0.70),
        (0.44, 0.70),
    ]
    d.polygon([(x * s, y * s) for x, y in v], fill=(255, 255, 255, 255))

    return img.resize((size, size), Image.LANCZOS)


def main() -> None:
    OUT.parent.mkdir(parents=True, exist_ok=True)
    sizes = [16, 24, 32, 48, 64, 128, 256]
    base = draw_icon(256)
    base.save(OUT, format="ICO", sizes=[(n, n) for n in sizes])
    base.save(OUT.parent / "icon.png")
    print("icon:", OUT)


if __name__ == "__main__":
    main()
