"""First-pass lamp art for the three-lamp codex.

注意：art/ui/lamps/ 下三张图标已在 2026-10-25 换成水彩绘制版，
重跑本脚本会用旧的扁平版覆盖它们。旧图备份在 art/ui/legacy/。

The three icons are color-graded variants of the existing lantern UI art with
distinct bamboo / mist-bridge / cloud motifs, so they stay in the same visual
family as the game. Run from the project root:
    python art/ui/lamps/make_lamps.py
"""
from __future__ import annotations

import math
import os
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont

BASE = os.path.join("assets", "ui", "lantern.png")
OUT = os.path.join("art", "ui", "lamps")
SIZE = 1024
FONT = "C:/Windows/Fonts/msyh.ttc"
FONT_BOLD = "C:/Windows/Fonts/msyhbd.ttc"


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(FONT_BOLD if bold else FONT, size)


def graded(base: Image.Image, tint: tuple[int, int, int], strength: float,
           brightness: float = 1.0, saturation: float = 1.0) -> Image.Image:
    rgb = base.convert("RGB")
    tint_layer = Image.new("RGB", rgb.size, tint)
    multiplied = ImageChops.multiply(rgb, tint_layer)
    out = Image.blend(rgb, multiplied, strength)
    out = ImageEnhance.Brightness(out).enhance(brightness)
    out = ImageEnhance.Color(out).enhance(saturation)
    out = out.convert("RGBA")
    out.putalpha(base.getchannel("A"))
    return out


def glow_layer(alpha: Image.Image, color: tuple[int, int, int], strength: float = 0.62) -> Image.Image:
    mask = alpha.filter(ImageFilter.GaussianBlur(34))
    mask = mask.point(lambda a: int(a * strength))
    layer = Image.new("RGBA", alpha.size, (*color, 0))
    layer.putalpha(mask)
    return layer


def leaf(draw: ImageDraw.ImageDraw, points: list[tuple[int, int]],
         fill: tuple[int, int, int, int], outline: tuple[int, int, int, int],
         vein: tuple[int, int, int, int]) -> None:
    draw.polygon(points, fill=fill)
    draw.line(points + [points[0]], fill=outline, width=5, joint="curve")
    a, b = points[0], points[2]
    draw.line([a, b], fill=vein, width=3)


def curved_leaf(draw: ImageDraw.ImageDraw, base: tuple[float, float], angle: float,
                length: float, width: float, fill: tuple[int, int, int, int],
                outline: tuple[int, int, int, int], highlight: tuple[int, int, int, int]) -> None:
    """A tapered leaf with a gentle curve, rotated around its base."""
    pts: list[tuple[float, float]] = []
    steps = 18
    for i in range(steps + 1):
        t = i / steps
        x = t * length
        y = math.sin(math.pi * t) * width * (0.30 + 0.70 * t) * 0.5
        pts.append((x, y))
    for i in range(steps, -1, -1):
        t = i / steps
        x = t * length
        y = -math.sin(math.pi * t) * width * (0.30 + 0.70 * t) * 0.5
        pts.append((x, y))
    a = math.radians(angle)
    ca, sa = math.cos(a), math.sin(a)
    placed = [(base[0] + x * ca - y * sa, base[1] + x * sa + y * ca) for x, y in pts]
    draw.polygon(placed, fill=fill)
    draw.line(placed + [placed[0]], fill=outline, width=5, joint="curve")
    # central vein + one highlight edge
    tip = (base[0] + length * ca, base[1] + length * sa)
    draw.line([base, tip], fill=outline, width=3)
    hi = [(base[0] + x * ca - y * sa, base[1] + x * sa + y * ca)
          for x, y in pts[:steps + 1]]
    if len(hi) > 2:
        draw.line(hi, fill=highlight, width=3, joint="curve")


def cloud_cluster(boxes: list[list[int]], fill: tuple[int, int, int, int],
                  outline: tuple[int, int, int, int]) -> Image.Image:
    """Overlapping ellipse union with one clean outer contour (no bubble inner lines)."""
    mask = Image.new("L", (SIZE, SIZE), 0)
    md = ImageDraw.Draw(mask)
    for box in boxes:
        md.ellipse(box, fill=255)
    outer = mask.filter(ImageFilter.MaxFilter(13))
    border = ImageChops.subtract(outer, mask)
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    fill_layer = Image.new("RGBA", (SIZE, SIZE), fill)
    layer.alpha_composite(Image.composite(fill_layer, Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0)), mask))
    border_layer = Image.new("RGBA", (SIZE, SIZE), outline)
    border_layer.putalpha(border.point(lambda a: int(a * (outline[3] / 255))))
    layer.alpha_composite(border_layer)
    return layer


def bamboo_back() -> Image.Image:
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # bamboo stalks at the edges, behind the lantern
    for x0, x1, alpha in ((54, 112, 225), (912, 970, 190)):
        d.rounded_rectangle([x0, 520, x1, 1020], radius=22,
                            fill=(47, 118, 72, alpha), outline=(13, 45, 28, 255), width=6)
        d.line([x0 + 15, 540, x0 + 15, 1000], fill=(111, 182, 99, 90), width=4)
        for y in (650, 770, 890):
            d.line([x0 - 6, y, x1 + 6, y - 4], fill=(18, 58, 34, 255), width=7)
            d.line([x0 - 4, y + 8, x1 + 4, y + 4], fill=(129, 190, 111, 170), width=3)
    # leaves fanning out behind the cap
    for base, angle, length, width in (
        ((188, 300), -58, 178, 98),
        ((216, 324), -30, 198, 104),
        ((250, 330), -5, 176, 92),
        ((838, 300), 238, 178, 98),
        ((812, 326), 210, 198, 104),
        ((780, 334), 185, 176, 92),
    ):
        curved_leaf(d, base, angle, length, width, (56, 132, 73, 225),
                    (10, 42, 25, 255), (104, 190, 113, 180))
    return layer


def bamboo_front() -> Image.Image:
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # small foreground leaves at the lower corners
    for base, angle, length, width in (
        ((80, 820), -38, 148, 84),
        ((132, 866), -8, 160, 88),
        ((928, 830), 218, 142, 82),
    ):
        curved_leaf(d, base, angle, length, width, (92, 174, 100, 230),
                    (10, 42, 25, 255), (139, 211, 133, 180))
    # a jade bead on the hanging loop
    d.ellipse([480, 68, 544, 132], fill=(104, 206, 143, 255), outline=(12, 49, 29, 255), width=7)
    d.arc([493, 80, 531, 118], 205, 335, fill=(213, 255, 216, 230), width=5)
    return layer


def mist_back() -> Image.Image:
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # pale moon behind the upper right of the lantern
    moon = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    md = ImageDraw.Draw(moon)
    md.ellipse([706, 128, 934, 356], fill=(207, 235, 247, 150))
    cut = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    cd = ImageDraw.Draw(cut)
    cd.ellipse([746, 94, 960, 308], fill=(0, 0, 0, 255))
    moon.putalpha(ImageChops.subtract(moon.getchannel("A"), cut.getchannel("A")))
    layer.alpha_composite(moon)
    # arched bridge silhouette behind the tassel
    d.arc([176, 700, 848, 1080], 182, 358, fill=(81, 137, 163, 235), width=30)
    d.arc([176, 700, 848, 1080], 182, 358, fill=(153, 204, 221, 235), width=8)
    for x in (226, 336, 688, 798):
        d.line([x, 888, x, 1005], fill=(70, 118, 141, 230), width=12)
        d.line([x - 8, 888, x - 8, 1005], fill=(171, 215, 228, 120), width=3)
    d.line([190, 938, 834, 938], fill=(183, 224, 235, 160), width=5)
    # small water reflections
    d.arc([250, 970, 520, 1040], 200, 340, fill=(198, 232, 241, 80), width=3)
    d.arc([560, 980, 830, 1045], 205, 335, fill=(198, 232, 241, 70), width=3)
    return layer


def mist_front() -> Image.Image:
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.arc([160, 350, 864, 760], 198, 342, fill=(210, 242, 252, 120), width=9)
    d.arc([120, 430, 900, 900], 205, 335, fill=(184, 227, 241, 85), width=7)
    d.arc([250, 520, 774, 860], 215, 325, fill=(226, 249, 255, 100), width=5)
    # small bridge finial detail at the top
    d.arc([450, 40, 574, 164], 195, 345, fill=(189, 228, 239, 220), width=6)
    return layer


def cloud_back() -> Image.Image:
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # low sun behind the top-left
    d.ellipse([90, 150, 310, 370], fill=(251, 207, 123, 100))
    # distant mountain silhouette at the bottom
    d.polygon([(70, 1010), (220, 800), (336, 922), (456, 762),
               (620, 952), (742, 820), (940, 1010)],
              fill=(79, 86, 66, 170))
    # unified cloud banks around the base
    layer.alpha_composite(cloud_cluster(
        [[80, 860, 330, 1020], [700, 840, 960, 1020],
         [300, 920, 560, 1040], [520, 890, 790, 1035]],
        (244, 220, 174, 150), (71, 59, 44, 220)))
    return layer


def cloud_front() -> Image.Image:
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    # gold cloud finial above the cap
    layer.alpha_composite(cloud_cluster(
        [[408, 62, 532, 152], [486, 50, 610, 140], [448, 92, 572, 182]],
        (255, 222, 152, 245), (82, 55, 33, 255)))
    d = ImageDraw.Draw(layer)
    # curls on the body edges
    d.arc([190, 490, 380, 690], 200, 330, fill=(255, 238, 194, 190), width=7)
    d.arc([650, 520, 840, 720], 210, 340, fill=(255, 238, 194, 170), width=7)
    # small cloud puffs at the lower corners
    layer.alpha_composite(cloud_cluster(
        [[56, 790, 226, 920], [796, 790, 966, 920]],
        (255, 232, 176, 220), (82, 55, 33, 235)))
    return layer


def compose(name: str, tint: tuple[int, int, int], strength: float,
            brightness: float, saturation: float,
            glow_color: tuple[int, int, int],
            back: Image.Image, front: Image.Image) -> Image.Image:
    base_img = Image.open(BASE).convert("RGBA").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    lamp = graded(base_img, tint, strength, brightness, saturation)
    canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    canvas.alpha_composite(glow_layer(lamp.getchannel("A"), glow_color))
    canvas.alpha_composite(back)
    canvas.alpha_composite(lamp)
    canvas.alpha_composite(front)
    # a soft inner rim light so the silhouette reads on dark cards
    rim = lamp.getchannel("A").filter(ImageFilter.GaussianBlur(3))
    rim_layer = Image.new("RGBA", (SIZE, SIZE), (255, 244, 201, 0))
    rim_layer.putalpha(rim.point(lambda a: int(a * 0.10)))
    canvas.alpha_composite(rim_layer)
    result = canvas.resize((256, 256), Image.Resampling.LANCZOS)
    result.save(os.path.join(OUT, name))
    return result


def text_center(draw: ImageDraw.ImageDraw, xy: tuple[int, int], text: str,
                f: ImageFont.FreeTypeFont, fill: tuple[int, int, int, int],
                outline: tuple[int, int, int, int] | None = None,
                outline_width: int = 3, anchor: str = "mm") -> None:
    if outline:
        for dx in range(-outline_width, outline_width + 1):
            for dy in range(-outline_width, outline_width + 1):
                if dx * dx + dy * dy <= outline_width * outline_width:
                    draw.text((xy[0] + dx, xy[1] + dy), text, font=f, fill=outline, anchor=anchor)
    draw.text(xy, text, font=f, fill=fill, anchor=anchor)


def preview(lamps: list[tuple[Image.Image, str, str, str, tuple[int, int, int]]]) -> None:
    W, H = 1200, 430
    img = Image.new("RGBA", (W, H), (9, 29, 25, 255))
    d = ImageDraw.Draw(img)
    # background glow / border
    d.rounded_rectangle([12, 12, W - 12, H - 12], radius=18,
                        fill=(13, 40, 33, 255), outline=(118, 104, 68, 190), width=2)
    d.rectangle([38, 92, W - 38, 93], fill=(112, 99, 65, 120))
    text_center(d, (W // 2, 46), "三 灯 图 鉴", font(34, True), (236, 218, 170, 255),
                (9, 22, 18, 255), 3)
    text_center(d, (W // 2, 78), "青竹 · 雾桥 · 云顶", font(16), (157, 181, 158, 255))
    card_w, card_h, gap = 326, 300, 28
    start_x = (W - (card_w * 3 + gap * 2)) // 2
    numerals = ("壹", "贰", "叁")
    for i, (lamp_img, name, subtitle, desc, accent) in enumerate(lamps):
        x = start_x + i * (card_w + gap)
        y = 104
        d.rounded_rectangle([x, y, x + card_w, y + card_h], radius=12,
                            fill=(17, 47, 38, 255), outline=(*accent, 170), width=2)
        d.rounded_rectangle([x + 10, y + 10, x + card_w - 10, y + 186], radius=9,
                            fill=(7, 22, 18, 255), outline=(*accent, 80), width=1)
        # small numeral plaque
        d.ellipse([x + 18, y + 18, x + 58, y + 58], fill=(9, 25, 20, 235),
                  outline=(*accent, 180), width=2)
        text_center(d, (x + 38, y + 37), numerals[i], font(15, True), (*accent, 255))
        scaled = lamp_img.resize((166, 166), Image.Resampling.LANCZOS)
        img.alpha_composite(scaled, (x + (card_w - 166) // 2, y + 18))
        text_center(d, (x + card_w // 2, y + 211), name, font(24, True), (242, 229, 195, 255),
                    (7, 18, 14, 255), 2)
        text_center(d, (x + card_w // 2, y + 241), subtitle, font(14), accent)
        text_center(d, (x + card_w // 2, y + 268), desc, font(13), (154, 177, 157, 255))
    text_center(d, (W // 2, H - 24), "第一版美术提案 · 等待确认后再接入图鉴", font(13),
                (139, 155, 130, 255))
    img.convert("RGB").save(os.path.join(OUT, "codex_preview.png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    specs = [
        ("lamp_01_bamboo.png", (110, 230, 135), 0.62, 1.12, 1.18, (114, 214, 141),
         bamboo_back(), bamboo_front(), "青竹灯", "第一盏 · 青竹山径", "竹影守山，灯芯初醒",
         (111, 191, 122)),
        ("lamp_02_mist.png", (110, 180, 245), 0.58, 1.16, 1.05, (107, 183, 225),
         mist_back(), mist_front(), "雾桥灯", "第二盏 · 雾桥旧渡", "雾渡旧桥，灯照归人",
         (116, 179, 211)),
        ("lamp_03_cloud.png", (255, 185, 95), 0.40, 1.05, 1.10, (232, 166, 92),
         cloud_back(), cloud_front(), "云顶灯", "第三盏 · 云顶归灯", "云开见顶，万灯归乡",
         (216, 157, 94)),
    ]
    made = []
    for filename, tint, strength, bright, sat, glow, back, front, name, subtitle, desc, accent in specs:
        made.append((compose(filename, tint, strength, bright, sat, glow, back, front),
                     name, subtitle, desc, accent))
    preview(made)
    print("wrote", OUT)
