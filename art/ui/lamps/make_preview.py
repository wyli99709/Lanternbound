"""2026-10-25 三灯图鉴与青竹护符的新版图标预览。

图标已换成水彩绘制版（雾桥灯 / 云顶灯 / 青竹护符），本脚本只负责排版预览，
不会重画 art/ui 下的图标本身。运行：
    python art/ui/lamps/make_preview.py
"""
from PIL import Image, ImageDraw, ImageFont

FONT = "C:/Windows/Fonts/msyh.ttc"
FONT_BOLD = "C:/Windows/Fonts/msyhbd.ttc"


def font(size, bold=False):
    return ImageFont.truetype(FONT_BOLD if bold else FONT, size)


def text_center(draw, xy, text, f, fill, outline=None, outline_width=3, anchor="mm"):
    if outline:
        for dx in range(-outline_width, outline_width + 1):
            for dy in range(-outline_width, outline_width + 1):
                if dx * dx + dy * dy <= outline_width * outline_width:
                    draw.text((xy[0] + dx, xy[1] + dy), text, font=f, fill=outline, anchor=anchor)
    draw.text(xy, text, font=f, fill=fill, anchor=anchor)


def preview_codex():
    W, H = 1200, 452
    img = Image.new("RGBA", (W, H), (9, 29, 25, 255))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([12, 12, W - 12, H - 12], radius=18,
                        fill=(13, 40, 33, 255), outline=(118, 104, 68, 190), width=2)
    d.rectangle([38, 92, W - 38, 93], fill=(112, 99, 65, 120))
    text_center(d, (W // 2, 46), "三 灯 图 鉴", font(34, True), (236, 218, 170, 255),
                (9, 22, 18, 255), 3)
    text_center(d, (W // 2, 78), "青竹 · 雾桥 · 云顶", font(16), (157, 181, 158, 255))
    cards = [
        ("art/ui/lamps/lamp_01_bamboo.png", "青竹灯", "第一盏 · 青竹山径", "竹影守山，灯芯初醒", (111, 191, 122)),
        ("art/ui/lamps/lamp_02_mist.png", "雾桥灯", "第二盏 · 雾桥旧渡", "雾渡旧桥，灯照归人", (116, 179, 211)),
        ("art/ui/lamps/lamp_03_cloud.png", "云顶灯", "第三盏 · 云顶归灯", "云开见顶，万灯归乡", (216, 157, 94)),
    ]
    card_w, card_h, gap = 326, 300, 28
    start_x = (W - (card_w * 3 + gap * 2)) // 2
    numerals = ("壹", "贰", "叁")
    for i, (path, name, subtitle, desc, accent) in enumerate(cards):
        x = start_x + i * (card_w + gap)
        y = 104
        d.rounded_rectangle([x, y, x + card_w, y + card_h], radius=12,
                            fill=(17, 47, 38, 255), outline=(*accent, 170), width=2)
        d.rounded_rectangle([x + 10, y + 10, x + card_w - 10, y + 186], radius=9,
                            fill=(7, 22, 18, 255), outline=(*accent, 80), width=1)
        d.ellipse([x + 18, y + 18, x + 58, y + 58], fill=(9, 25, 20, 235),
                  outline=(*accent, 180), width=2)
        text_center(d, (x + 38, y + 37), numerals[i], font(15, True), (*accent, 255))
        lamp = Image.open(path).convert("RGBA").resize((166, 166), Image.LANCZOS)
        img.alpha_composite(lamp, (x + (card_w - 166) // 2, y + 18))
        text_center(d, (x + card_w // 2, y + 211), name, font(24, True), (242, 229, 195, 255),
                    (7, 18, 14, 255), 2)
        text_center(d, (x + card_w // 2, y + 241), subtitle, font(14), accent)
        text_center(d, (x + card_w // 2, y + 268), desc, font(13), (154, 177, 157, 255))
    text_center(d, (W // 2, H - 30), "2026-10-25 图标更新 · 水彩版", font(13), (139, 155, 130, 255))
    img.convert("RGB").save("art/ui/lamps/codex_preview.png")


def preview_charm():
    W, H = 460, 500
    img = Image.new("RGBA", (W, H), (12, 34, 28, 255))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([12, 12, W - 12, H - 12], radius=16, fill=(17, 47, 38, 255),
                        outline=(111, 168, 122, 180), width=2)
    icon = Image.open("art/ui/items/bamboo_charm.png").convert("RGBA").resize((340, 340), Image.LANCZOS)
    img.alpha_composite(icon, (60, 24))
    d.text((230, 390), "青竹护符", font=font(28), fill=(240, 226, 190, 255), anchor="mm")
    d.text((230, 425), "生命 +18  ·  青竹山径 C 区掉落",
           font=font(15), fill=(157, 190, 160, 255), anchor="mm")
    d.text((230, 460), "2026-10-25 图标更新 · 水彩版",
           font=font(15), fill=(127, 148, 126, 255), anchor="mm")
    img.convert("RGB").save("art/ui/items/bamboo_charm_preview.png")


if __name__ == "__main__":
    preview_codex()
    preview_charm()
    print("previews updated")
