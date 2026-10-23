"""Temporary codex scroll and victory light-pillar art."""
from __future__ import annotations

import math
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = os.path.join("art", "ui", "codex")
FONT = "C:/Windows/Fonts/msyh.ttc"
FONT_BOLD = "C:/Windows/Fonts/msyhbd.ttc"


def font(size, bold=False):
    return ImageFont.truetype(FONT_BOLD if bold else FONT, size)


def draw_glow(size, color, radius, strength):
    mask = Image.new("L", size, 0)
    d = ImageDraw.Draw(mask)
    d.ellipse([0, 0, size[0] - 1, size[1] - 1], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(radius))
    layer = Image.new("RGBA", size, (*color, 0))
    layer.putalpha(mask.point(lambda a: int(a * strength)))
    return layer


def make_codex():
    W, H = 512, 320
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # outer glow
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([40, 40, W - 40, H - 40], fill=(241, 190, 102, 60))
    glow = glow.filter(ImageFilter.GaussianBlur(24))
    img.alpha_composite(glow)
    d = ImageDraw.Draw(img)
    # rolled ends
    for x in (18, 462):
        d.rounded_rectangle([x, 52, x + 32, 286], radius=15, fill=(67, 50, 32, 255),
                            outline=(23, 19, 14, 255), width=5)
        d.rounded_rectangle([x + 6, 66, x + 26, 272], radius=8, fill=(122, 88, 48, 220),
                            outline=(43, 31, 19, 255), width=2)
        d.ellipse([x - 8, 39, x + 40, 73], fill=(192, 146, 81, 255),
                  outline=(47, 32, 18, 255), width=4)
        d.ellipse([x - 8, 266, x + 40, 300], fill=(192, 146, 81, 255),
                  outline=(47, 32, 18, 255), width=4)
    # parchment
    d.rounded_rectangle([50, 66, 462, 276], radius=16, fill=(238, 219, 171, 255),
                        outline=(83, 60, 34, 255), width=5)
    d.rounded_rectangle([64, 80, 448, 262], radius=11, fill=(250, 237, 201, 255),
                        outline=(176, 139, 83, 180), width=2)
    # bamboo corners
    for x, y, flip in ((84, 90, 1), (428, 90, -1), (84, 250, 1), (428, 250, -1)):
        d.line([x, y, x + 20 * flip, y + 16], fill=(64, 121, 72, 220), width=4)
        d.line([x, y + 12, x + 12 * flip, y + 26], fill=(64, 121, 72, 190), width=3)
    # title
    f = font(30, True)
    d.text((W // 2, 104), "三灯图鉴", font=f, fill=(65, 48, 29, 255), anchor="mm")
    # three sockets
    slots = [(128, 202), (256, 202), (384, 202)]
    for i, (x, y) in enumerate(slots):
        color = (80, 151, 98) if i == 0 else (118, 103, 76)
        d.ellipse([x - 39, y - 39, x + 39, y + 39], fill=(39, 58, 47, 245),
                  outline=(198, 157, 91, 255), width=4)
        d.ellipse([x - 31, y - 31, x + 31, y + 31], fill=(22, 37, 30, 255),
                  outline=color, width=3)
        # rune marks
        d.arc([x - 24, y - 24, x + 24, y + 24], 30, 150, fill=(*color, 180), width=3)
        d.arc([x - 24, y - 24, x + 24, y + 24], 210, 330, fill=(*color, 180), width=3)
        d.ellipse([x - 8, y - 8, x + 8, y + 8], fill=(*color, 140))
    # tiny labels
    fs = font(12)
    for i, label in enumerate(("青竹", "雾桥", "云顶")):
        d.text((slots[i][0], 250), label, font=fs, fill=(115, 88, 51, 255), anchor="mm")
    # bottom decorative knot
    d.ellipse([249, 264, 263, 278], fill=(166, 48, 39, 255),
              outline=(74, 22, 18, 255), width=2)
    d.line([256, 278, 256, 292], fill=(166, 48, 39, 255), width=4)
    img.save(os.path.join(OUT, "codex_scroll.png"))

    # Approval preview on a dark background
    pv = Image.new("RGBA", (720, 470), (9, 25, 21, 255))
    pd = ImageDraw.Draw(pv)
    pd.rounded_rectangle([12, 12, 708, 458], radius=16, fill=(15, 43, 35, 255),
                         outline=(123, 106, 70, 190), width=2)
    pv.alpha_composite(img, (104, 45))
    pd.text((360, 405), "图鉴素材提案 · 灯位进入后点亮", font=font(18), fill=(224, 205, 161, 255), anchor="mm")
    pd.text((360, 436), "后续可直接替换为正式美术", font=font(13), fill=(126, 151, 128, 255), anchor="mm")
    pv.convert("RGB").save(os.path.join(OUT, "codex_scroll_preview.png"))


def make_pillar():
    W, H = 240, 500
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # soft outer halo
    halo = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    hd = ImageDraw.Draw(halo)
    hd.ellipse([38, 30, 202, 480], fill=(255, 196, 90, 58))
    halo = halo.filter(ImageFilter.GaussianBlur(28))
    img.alpha_composite(halo)
    d = ImageDraw.Draw(img)
    # tapered beam
    beam = [(92, 480), (148, 480), (130, 20), (110, 20)]
    d.polygon(beam, fill=(255, 224, 147, 90))
    d.polygon([(100, 480), (140, 480), (125, 30), (115, 30)], fill=(255, 243, 190, 130))
    d.line([120, 474, 120, 30], fill=(255, 252, 220, 200), width=7)
    # base rings
    d.ellipse([48, 420, 192, 492], fill=(27, 52, 42, 220), outline=(241, 191, 98, 255), width=4)
    d.ellipse([76, 438, 164, 480], fill=(255, 208, 116, 230), outline=(90, 54, 26, 255), width=3)
    d.arc([34, 444, 206, 520], 180, 360, fill=(255, 224, 143, 210), width=5)
    # rising sparks
    for i in range(14):
        x = 70 + (i * 37) % 100
        y = 400 - (i * 53) % 350
        r = 1 + i % 3
        d.ellipse([x, y, x + r, y + r], fill=(255, 240, 184, 180))
    # top seal
    d.ellipse([94, 8, 146, 60], fill=(34, 67, 52, 220), outline=(241, 191, 98, 255), width=4)
    d.ellipse([108, 22, 132, 46], fill=(255, 216, 135, 240))
    img.save(os.path.join(OUT, "exit_pillar.png"))

    pv = Image.new("RGBA", (520, 580), (9, 25, 21, 255))
    pd = ImageDraw.Draw(pv)
    pd.rounded_rectangle([12, 12, 508, 568], radius=16, fill=(15, 43, 35, 255),
                         outline=(123, 106, 70, 190), width=2)
    pv.alpha_composite(img, (140, 30))
    pd.text((260, 535), "通关光柱素材提案 · W 返回主菜单", font=font(17),
            fill=(224, 205, 161, 255), anchor="mm")
    pv.convert("RGB").save(os.path.join(OUT, "exit_pillar_preview.png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    make_codex()
    make_pillar()
    print("wrote", OUT)
