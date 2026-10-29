"""Dedicated 青竹护符 icon (green jade charm with bamboo leaves).

注意：bamboo_charm.png 已在 2026-10-25 换成水彩绘制版，
重跑本脚本会用旧的扁平版覆盖它。旧图备份在 art/ui/legacy/。
"""
from __future__ import annotations

import math
import os
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

BASE = os.path.join("assets", "ui", "charm.png")
OUT = os.path.join("art", "ui", "items")
SIZE = 1024


def curved_leaf(d, base, angle, length, width, fill, outline, highlight):
    pts = []
    steps = 18
    for i in range(steps + 1):
        t = i / steps
        x = t * length
        y = math.sin(math.pi * t) * width * (0.3 + 0.7 * t) * 0.5
        pts.append((x, y))
    for i in range(steps, -1, -1):
        t = i / steps
        x = t * length
        y = -math.sin(math.pi * t) * width * (0.3 + 0.7 * t) * 0.5
        pts.append((x, y))
    a = math.radians(angle)
    ca, sa = math.cos(a), math.sin(a)
    placed = [(base[0] + x * ca - y * sa, base[1] + x * sa + y * ca) for x, y in pts]
    d.polygon(placed, fill=fill)
    d.line(placed + [placed[0]], fill=outline, width=5, joint="curve")
    tip = (base[0] + length * ca, base[1] + length * sa)
    d.line([base, tip], fill=outline, width=3)
    hi = [(base[0] + x * ca - y * sa, base[1] + x * sa + y * ca) for x, y in pts[:steps + 1]]
    d.line(hi, fill=highlight, width=3, joint="curve")


def main():
    os.makedirs(OUT, exist_ok=True)
    base = Image.open(BASE).convert("RGBA").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    rgb = base.convert("RGB")
    tint = Image.new("RGB", rgb.size, (125, 220, 145))
    graded = Image.blend(rgb, ImageChops.multiply(rgb, tint), 0.42)
    graded = ImageEnhance.Brightness(graded).enhance(1.08)
    graded = ImageEnhance.Color(graded).enhance(1.12).convert("RGBA")
    graded.putalpha(base.getchannel("A"))

    canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    glow_mask = graded.getchannel("A").filter(ImageFilter.GaussianBlur(30))
    glow = Image.new("RGBA", (SIZE, SIZE), (118, 220, 145, 0))
    glow.putalpha(glow_mask.point(lambda a: int(a * 0.52)))
    canvas.alpha_composite(glow)
    canvas.alpha_composite(graded)

    d = ImageDraw.Draw(canvas)
    # bamboo leaves behind the jade
    for b, a, l, w in (
        ((190, 280), -50, 230, 108),
        ((230, 300), -18, 250, 115),
        ((240, 350), 18, 205, 94),
        ((820, 310), 225, 220, 104),
        ((786, 350), 195, 190, 90),
    ):
        curved_leaf(d, b, a, l, w, (62, 144, 82, 235), (12, 45, 28, 255),
                    (120, 204, 126, 190))
    # bamboo stalk on the right edge
    d.rounded_rectangle([900, 400, 960, 930], radius=24, fill=(50, 122, 74, 230),
                        outline=(12, 45, 28, 255), width=6)
    for y in (520, 650, 780):
        d.line([894, y, 966, y - 4], fill=(13, 50, 30, 255), width=7)
        d.line([896, y + 8, 964, y + 4], fill=(132, 196, 113, 180), width=3)
    d.line([915, 420, 915, 900], fill=(122, 190, 107, 90), width=4)
    # a few foreground leaves for depth
    for b, a, l, w in (
        ((130, 760), -35, 190, 88),
        ((860, 700), 210, 180, 86),
    ):
        curved_leaf(d, b, a, l, w, (89, 174, 98, 235), (12, 45, 28, 255),
                    (144, 216, 137, 190))

    out = canvas.resize((256, 256), Image.Resampling.LANCZOS)
    out.save(os.path.join(OUT, "bamboo_charm.png"))

    # a larger approval preview on a dark card
    preview = Image.new("RGBA", (460, 500), (12, 34, 28, 255))
    pd = ImageDraw.Draw(preview)
    pd.rounded_rectangle([12, 12, 448, 488], radius=16, fill=(17, 47, 38, 255),
                         outline=(111, 168, 122, 180), width=2)
    big = canvas.resize((340, 340), Image.Resampling.LANCZOS)
    preview.alpha_composite(big, (60, 24))
    from PIL import ImageFont
    f = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 28)
    fs = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 15)
    pd.text((230, 390), "青竹护符", font=f, fill=(240, 226, 190, 255), anchor="mm")
    pd.text((230, 425), "生命 +18  ·  青竹山径 C 区掉落", font=fs, fill=(157, 190, 160, 255), anchor="mm")
    pd.text((230, 460), "专属图标提案 · 后续美工可替换", font=fs, fill=(127, 148, 126, 255), anchor="mm")
    preview.convert("RGB").save(os.path.join(OUT, "bamboo_charm_preview.png"))
    print("wrote", OUT)


if __name__ == "__main__":
    main()
