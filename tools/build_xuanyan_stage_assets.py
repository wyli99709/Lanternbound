"""Build transparent 2x2 RGBA sheets for Xuanyan stage decals and calligraphy seals.

Outputs (both 1024x1024 = 2x2 of 512x512 RGBA):
- assets/vfx/xuanyan_ground_decals.png
    0 (0,0): O ground shattered ink crater
    1 (1,0): H blood-crimson + black ink scorched ritual ring
    2 (0,1): U horizontal dry-brush ink skid/tear streak
    3 (1,1): Centered jagged sumi-e stone chunk (extracted cleanest shard for physics bounce)
- assets/vfx/xuanyan_seals_fx.png
    0 (0,0): L icy-cyan + black ink calligraphy target seal (瞬印)
    1 (1,0): O ground perspective lock-on seal ellipse
    2 (0,1): Lamp Mark blooming black ink + gold-crimson lotus burst (墨莲绽裂)
    3 (1,1): U razor 4-point iaido glint star with ink wisps
"""

from __future__ import annotations

import math
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
DECAL_SRC = Path(
    r"C:/Users/Lbest/.gemini/antigravity/brain/d6613966-cc2f-4f74-95e7-c99cc2a33c83/sumie_ground_vfx_sheet_clean_1796306615711.jpg"
)
INK_SWEEP = ROOT / "art/boss_finish/ink_sweep.png"
KILL_GLYPH = ROOT / "art/boss_finish/kill_glyph.png"
GOLDEN_ORN = ROOT / "assets/vfx/golden_ornaments.png"
SPIN_ORN = ROOT / "assets/vfx/spin_ornaments.png"
PREVIEW_OUT = Path(
    r"C:/Users/Lbest/.gemini/antigravity/brain/d6613966-cc2f-4f74-95e7-c99cc2a33c83/stage_vfx_assets_preview.png"
)


def white_matte_to_rgba(rgb_img: Image.Image) -> Image.Image:
    """Convert pure-white background painted art cleanly into prematted RGBA."""
    arr = np.array(rgb_img.convert("RGB")).astype(np.float32) / 255.0
    # Distance from pure white (captures both black ink and colored red/cyan pigment!)
    max_c = np.max(arr, axis=2)
    min_c = np.min(arr, axis=2)
    # Dark ink has low max_c; saturated colored ink (like blood red!) has low min_c
    inkness = np.maximum(1.0 - max_c, (1.0 - min_c) * 0.78)
    alpha = np.clip((inkness - 0.06) / 0.34, 0.0, 1.0) ** 0.85

    # Un-premultiply color cleanly against white background to remove light edge halos
    a_safe = np.maximum(alpha, 0.08)[..., None]
    unwhite = np.clip((arr - (1.0 - a_safe)) / a_safe, 0.0, 1.0)
    # Mix carefully: preserve deep dark blacks and rich reds without oversaturating faint antialias pixels
    rgb_out = np.where(alpha[..., None] > 0.22, unwhite, arr * 0.4)
    rgba = np.dstack([rgb_out, alpha])
    return Image.fromarray(np.clip(rgba * 255.0, 0, 255).astype(np.uint8), "RGBA")


def crop_largest_component(cell_rgba: Image.Image) -> Image.Image:
    """For bottom-right debris cluster, extract the boldest single jagged rock chunk centered cleanly."""
    arr = np.array(cell_rgba)
    mask = arr[..., 3] > 60
    h, w = mask.shape
    vis = np.zeros_like(mask)
    best: list[tuple[int, int]] = []
    ys, xs = np.where(mask)
    for sy, sx in zip(ys.tolist(), xs.tolist()):
        if vis[sy, sx]:
            continue
        comp = []
        q = deque([(sy, sx)])
        vis[sy, sx] = True
        while q:
            cy, cx = q.popleft()
            comp.append((cy, cx))
            for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                if 0 <= ny < h and 0 <= nx < w and not vis[ny, nx] and mask[ny, nx]:
                    vis[ny, nx] = True
                    q.append((ny, nx))
        if len(comp) > len(best):
            best = comp
    out = np.zeros_like(arr)
    for cy, cx in best:
        out[cy, cx] = arr[cy, cx]
    # Include soft antialias border around best component
    keep = Image.fromarray((out[..., 3] > 0).astype(np.uint8) * 255, "L").filter(ImageFilter.MaxFilter(size=5))
    keep_mask = np.array(keep) > 0
    arr_final = np.where(keep_mask[..., None], arr, 0)
    im = Image.fromarray(arr_final, "RGBA")
    bbox = im.getbbox()
    if bbox is None:
        return cell_rgba
    piece = im.crop(bbox)
    scale = min(380.0 / max(1, piece.width), 380.0 / max(1, piece.height))
    piece = piece.resize((max(32, int(piece.width * scale)), max(32, int(piece.height * scale))), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    canvas.alpha_composite(piece, ((w - piece.width) // 2, (h - piece.height) // 2))
    return canvas


def build_ground_decals() -> Path:
    src = Image.open(DECAL_SRC).convert("RGB")
    sw, sh = src.size
    hw, hh = sw // 2, sh // 2
    cell = 512
    sheet = Image.new("RGBA", (cell * 2, cell * 2), (0, 0, 0, 0))

    coords = [(0, 0), (1, 0), (0, 1), (1, 1)]
    for idx, (gx, gy) in enumerate(coords):
        quad = src.crop((gx * hw, gy * hh, (gx + 1) * hw, (gy + 1) * hh))
        rgba = white_matte_to_rgba(quad)
        bbox = rgba.getbbox()
        if bbox is not None and idx != 3:
            cropped = rgba.crop(bbox)
            scale = min((cell - 32) / max(1, cropped.width), (cell - 32) / max(1, cropped.height))
            nw, nh = max(32, int(cropped.width * scale)), max(32, int(cropped.height * scale))
            cropped = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
            tile = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
            tile.alpha_composite(cropped, ((cell - nw) // 2, (cell - nh) // 2))
        else:
            tile = rgba.resize((cell, cell), Image.Resampling.LANCZOS)
            if idx == 3:
                tile = crop_largest_component(tile)
        sheet.alpha_composite(tile, (gx * cell, gy * cell))

    out = ROOT / "assets/vfx/xuanyan_ground_decals.png"
    sheet.save(out)
    return out


def brush_circle(draw: ImageDraw.ImageDraw, cx: float, cy: float, rx: float, ry: float, width: int, col: tuple[int, int, int, int], seed: int, ticks: bool = False) -> None:
    rng = np.random.default_rng(seed)
    steps = 120
    pts = []
    for i in range(steps + 1):
        a = (i / steps) * math.tau
        jit = 1.0 + 0.03 * math.sin(a * 7.0 + seed) + float(rng.normal(0, 0.008))
        pts.append((cx + math.cos(a) * rx * jit, cy + math.sin(a) * ry * jit))
    draw.line(pts, fill=col, width=width, joint="curve")
    if ticks:
        for k in range(8):
            a = k * (math.tau / 8.0) + 0.12
            p0 = (cx + math.cos(a) * rx * 1.12, cy + math.sin(a) * ry * 1.12)
            p1 = (cx + math.cos(a) * rx * 0.72, cy + math.sin(a) * ry * 0.72)
            draw.line([p0, p1], fill=col, width=max(3, width // 2))


def make_cell_l_seal(cell: int) -> Image.Image:
    """0 (0,0): L calligraphic circular target seal (deep ink + icy cyan rim + glyph)."""
    im = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
    draw = ImageDraw.Draw(im)
    cx = cy = cell // 2
    brush_circle(draw, cx, cy, 178, 178, 18, (12, 11, 18, 240), 11, ticks=True)
    brush_circle(draw, cx, cy, 152, 152, 8, (150, 212, 255, 235), 19, ticks=False)
    # Crosshair blade ticks
    for a_deg in (45, 135, 225, 315):
        a = math.radians(a_deg)
        p0 = (cx + math.cos(a) * 195, cy + math.sin(a) * 195)
        p1 = (cx + math.cos(a) * 84, cy + math.sin(a) * 84)
        draw.line([p0, p1], fill=(12, 11, 18, 230), width=8)
        draw.line([p0, p1], fill=(195, 232, 255, 220), width=3)
    # Embed stylized cropped center mark from kill_glyph or sharp vertical calligraphy stroke
    draw.polygon([(cx, cy - 115), (cx + 18, cy), (cx, cy + 115), (cx - 18, cy)], fill=(12, 11, 18, 245))
    draw.polygon([(cx, cy - 92), (cx + 7, cy), (cx, cy + 92), (cx - 7, cy)], fill=(210, 242, 255, 245))
    return im


def make_cell_o_lock(cell: int) -> Image.Image:
    """1 (1,0): O ground perspective lock-on array."""
    im = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
    draw = ImageDraw.Draw(im)
    cx = cy = cell // 2
    brush_circle(draw, cx, cy, 212, 86, 16, (14, 12, 18, 235), 31, ticks=True)
    brush_circle(draw, cx, cy, 156, 62, 7, (255, 206, 104, 240), 37, ticks=False)
    brush_circle(draw, cx, cy, 86, 34, 5, (255, 244, 214, 230), 41, ticks=False)
    # Four inward directional arrows
    for dx, dy in ((-1, 0), (1, 0)):
        draw.polygon([(cx + dx * 48, cy), (cx + dx * 185, cy - 18), (cx + dx * 185, cy + 18)], fill=(14, 12, 18, 220))
        draw.line([(cx + dx * 62, cy), (cx + dx * 175, cy)], fill=(255, 222, 130, 235), width=5)
    return im


def make_cell_lotus_burst(cell: int) -> Image.Image:
    """2 (0,1): Lamp Mark blooming black ink + gold-crimson lotus explosion."""
    im = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
    draw = ImageDraw.Draw(im)
    cx = cy = cell // 2
    # 8 outer ink lotus petals
    for i in range(8):
        a = i * (math.tau / 8.0)
        ca, sa = math.cos(a), math.sin(a)
        pa, psa = -sa, ca
        pts = [
            (cx + ca * 26, cy + sa * 26),
            (cx + ca * 112 + pa * 46, cy + sa * 112 + psa * 46),
            (cx + ca * 218, cy + sa * 218),
            (cx + ca * 112 - pa * 46, cy + sa * 112 - psa * 46),
        ]
        draw.polygon(pts, fill=(14, 12, 18, 238))
        inner = [
            (cx + ca * 30, cy + sa * 30),
            (cx + ca * 96 + pa * 22, cy + sa * 96 + psa * 22),
            (cx + ca * 175, cy + sa * 175),
            (cx + ca * 96 - pa * 22, cy + sa * 96 - psa * 22),
        ]
        draw.polygon(inner, fill=(224, 54, 42, 230) if i % 2 == 0 else (255, 198, 86, 235))
    # Bright radiant core
    draw.ellipse([cx - 58, cy - 58, cx + 58, cy + 58], fill=(255, 165, 62, 240))
    draw.ellipse([cx - 34, cy - 34, cx + 34, cy + 34], fill=(255, 246, 214, 255))
    rng = np.random.default_rng(77)
    for _ in range(36):
        a = float(rng.uniform(0, math.tau))
        r = float(rng.uniform(130, 236))
        rad = float(rng.uniform(3, 9))
        px, py = cx + math.cos(a) * r, cy + math.sin(a) * r
        draw.ellipse([px - rad, py - rad, px + rad, py + rad], fill=(12, 10, 16, 225))
    return im


def make_cell_star_glint(cell: int) -> Image.Image:
    """3 (1,1): U razor 4-point iaido glint star with dark ink outline."""
    im = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
    draw = ImageDraw.Draw(im)
    cx = cy = cell // 2
    outer = [
        (cx, cy - 226), (cx + 28, cy - 28),
        (cx + 226, cy), (cx + 28, cy + 28),
        (cx, cy + 226), (cx - 28, cy + 28),
        (cx - 226, cy), (cx - 28, cy - 28),
    ]
    draw.polygon(outer, fill=(14, 12, 18, 245))
    mid = [
        (cx, cy - 196), (cx + 18, cy - 18),
        (cx + 196, cy), (cx + 18, cy + 18),
        (cx, cy + 196), (cx - 18, cy + 18),
        (cx - 196, cy), (cx - 18, cy - 18),
    ]
    draw.polygon(mid, fill=(255, 210, 102, 250))
    core = [
        (cx, cy - 140), (cx + 9, cy - 9),
        (cx + 140, cy), (cx + 9, cy + 9),
        (cx, cy + 140), (cx - 9, cy + 9),
        (cx - 140, cy), (cx - 9, cy - 9),
    ]
    draw.polygon(core, fill=(255, 252, 240, 255))
    brush_circle(draw, cx, cy, 86, 86, 7, (14, 12, 18, 210), 89, ticks=False)
    return im


def build_seals_fx() -> Path:
    cell = 512
    sheet = Image.new("RGBA", (cell * 2, cell * 2), (0, 0, 0, 0))
    sheet.alpha_composite(make_cell_l_seal(cell), (0, 0))
    sheet.alpha_composite(make_cell_o_lock(cell), (cell, 0))
    sheet.alpha_composite(make_cell_lotus_burst(cell), (0, cell))
    sheet.alpha_composite(make_cell_star_glint(cell), (cell, cell))
    out = ROOT / "assets/vfx/xuanyan_seals_fx.png"
    sheet.save(out)
    return out


def render_preview(paths: list[Path]) -> None:
    tile = 460
    canvas = Image.new("RGBA", (tile * 2 + 60, tile + 40), (24, 24, 32, 255))
    for i, p in enumerate(paths):
        im = Image.open(p).convert("RGBA")
        bg = Image.new("RGBA", (tile, tile), (36, 46, 44, 255))
        light = Image.new("RGBA", (tile, tile // 2), (218, 206, 178, 255))
        bg.alpha_composite(light, (0, tile // 2))
        thumb = im.copy()
        thumb.thumbnail((tile - 16, tile - 16), Image.Resampling.LANCZOS)
        bg.alpha_composite(thumb, ((tile - thumb.width) // 2, (tile - thumb.height) // 2))
        ImageDraw.Draw(bg).text((10, 10), p.name, fill=(255, 245, 210, 255))
        canvas.alpha_composite(bg, (20 + i * (tile + 20), 20))
    canvas.convert("RGB").save(PREVIEW_OUT)


def main() -> None:
    p1 = build_ground_decals()
    p2 = build_seals_fx()
    render_preview([p1, p2])
    print("Built stage VFX assets:", p1.name, p2.name)


if __name__ == "__main__":
    main()
