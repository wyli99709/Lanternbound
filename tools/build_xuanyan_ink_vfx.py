"""Build transparent RGBA sumi-e ink-wash VFX sprite sheets for Xuanyan skills.

Uses the project's painted ink/burst textures plus procedural brush splatter
geometry to emit clean pre-matted RGBA sprite sheets without external AI deps:
- assets/vfx/xuanyan_ink_slashes.png (2x2 x 640: pure deep sumi-e black ink)
- assets/vfx/xuanyan_ink_cores.png   (2x2 x 640: aligned white luminous cores for palette tinting)
- assets/vfx/xuanyan_ink_burst_h.png (4x2 x 448: Skill H ink + molten gold awakening eruption)
- assets/vfx/xuanyan_ink_plunge_o.png(4x2 x 448: Skill O wide ground sumi-e shockwave plunge)
"""

from __future__ import annotations

import math
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
INK_SRC = ROOT / "art/boss_finish/ink_sweep.png"
BURST_SRC = ROOT / "assets/vfx/sunfall_burst.png"
DETAIL_SRC = ROOT / "assets/vfx/sunfall_details.png"
AI_WAVE_SRC = Path(
    r"C:/Users/Lbest/.gemini/antigravity/brain/d6613966-cc2f-4f74-95e7-c99cc2a33c83/ai_ink_wave_raw_1796295527713.jpg"
)
PREVIEW_OUT = Path(
    r"C:/Users/Lbest/.gemini/antigravity/brain/d6613966-cc2f-4f74-95e7-c99cc2a33c83/ink_vfx_sheets_preview.png"
)


def crop_ink_main() -> Image.Image:
    src = Image.open(INK_SRC).convert("RGBA")
    arr = np.array(src)
    # Trim blank padding and isolate the strong lower-middle sweeping stroke if margins exist
    a = arr[..., 3]
    ys, xs = np.where(a > 12)
    cropped = src.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
    return cropped


def make_ink_and_core_cell(
    base_stroke: Image.Image,
    cell: int,
    angle_deg: float,
    scale_x: float,
    scale_y: float,
    flip_x: bool = False,
    flip_y: bool = False,
    seed: int = 1,
    double_cross: bool = False,
) -> tuple[Image.Image, Image.Image]:
    """Produce a paired (sumi_ink, white_core) 640x640 RGBA cell."""
    ink_canvas = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
    core_canvas = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))

    def stamp_pass(rot: float, sx: float, sy: float, fx: bool, fy: bool) -> Image.Image:
        img = base_stroke.copy()
        if fx:
            img = img.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        if fy:
            img = img.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
        bw, bh = img.size
        target_w = max(32, int(cell * 0.88 * sx))
        target_h = max(32, int(cell * 0.88 * (bh / max(1, bw)) * sy))
        img = img.resize((target_w, target_h), Image.Resampling.LANCZOS)
        layer = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
        layer.alpha_composite(img, ((cell - target_w) // 2, (cell - target_h) // 2))
        if abs(rot) > 0.1:
            layer = layer.rotate(rot, resample=Image.Resampling.BICUBIC, expand=False)
        return layer

    stroke_alpha_src = stamp_pass(angle_deg, scale_x, scale_y, flip_x, flip_y)
    if double_cross:
        second = stamp_pass(angle_deg - 66.0, scale_x * 0.96, scale_y * 0.9, not flip_x, True)
        stroke_alpha_src = Image.alpha_composite(stroke_alpha_src, second)

    arr = np.array(stroke_alpha_src)
    alpha = arr[..., 3].astype(np.float32) / 255.0

    # Boost crispness of painted ink alpha so edges pop cleanly against dark/light maps
    ink_alpha = np.clip(alpha * 1.45, 0.0, 1.0) ** 0.72

    # Subtle mottled calligraphy wash inside the ink body
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:cell, 0:cell]
    grain = (
        0.5
        + 0.25 * np.sin(xx * 0.045 + yy * 0.025 + seed)
        + 0.25 * np.cos(xx * 0.022 - yy * 0.055)
    )
    ink_rgb = np.zeros((cell, cell, 3), dtype=np.uint8)
    # Deep sumi-e black (R:8-24, G:7-22, B:11-28)
    ink_rgb[..., 0] = np.clip(9 + grain * 15, 0, 255).astype(np.uint8)
    ink_rgb[..., 1] = np.clip(8 + grain * 13, 0, 255).astype(np.uint8)
    ink_rgb[..., 2] = np.clip(12 + grain * 17, 0, 255).astype(np.uint8)

    ink_rgba = np.dstack([ink_rgb, np.clip(ink_alpha * 255.0, 0, 255).astype(np.uint8)])
    ink_canvas = Image.fromarray(ink_rgba, "RGBA")

    # Add crisp organic ink droplets & dry-brush tail streaks around the stroke bbox
    draw = ImageDraw.Draw(ink_canvas)
    ys, xs = np.where(ink_alpha > 0.35)
    if len(xs) > 20:
        for _ in range(38):
            idx = int(rng.integers(0, len(xs)))
            cx = float(xs[idx]) + float(rng.normal(0, 28))
            cy = float(ys[idx]) + float(rng.normal(0, 26))
            rad = float(rng.uniform(2.2, 8.8))
            op = int(rng.integers(150, 245))
            if cx < 14 or cx > cell - 14 or cy < 14 or cy > cell - 14:
                continue
            ang = math.radians(angle_deg) + float(rng.uniform(-0.45, 0.45))
            elong = float(rng.uniform(1.0, 2.8))
            p0 = (cx - math.cos(ang) * rad * elong, cy - math.sin(ang) * rad * elong)
            p1 = (cx + math.cos(ang) * rad * elong, cy + math.sin(ang) * rad * elong)
            draw.line([p0, p1], fill=(12, 10, 16, op), width=max(2, int(rad * 1.1)))
            draw.ellipse([cx - rad * 0.7, cy - rad * 0.7, cx + rad * 0.7, cy + rad * 0.7], fill=(10, 9, 14, op))

    # Build sharp inner cutting filament (neutral white, eroded spine so thick black ink border surrounds it)
    core_mask_img = Image.fromarray(np.clip(ink_alpha * 255.0, 0, 255).astype(np.uint8), "L")
    eroded = core_mask_img.filter(ImageFilter.MinFilter(size=31)).filter(ImageFilter.GaussianBlur(radius=5.0))
    eroded_arr = np.array(eroded).astype(np.float32) / 255.0
    core_alpha = np.clip((eroded_arr ** 1.05) * 1.45, 0.0, 0.96)
    core_rgba = np.zeros((cell, cell, 4), dtype=np.uint8)
    core_rgba[..., :3] = 255
    core_rgba[..., 3] = np.clip(core_alpha * 255.0, 0, 255).astype(np.uint8)
    core_canvas = Image.fromarray(core_rgba, "RGBA")

    return ink_canvas, core_canvas


def build_slash_sheets() -> tuple[Path, Path]:
    stroke = crop_ink_main()
    cell = 640
    ink_sheet = Image.new("RGBA", (cell * 2, cell * 2), (0, 0, 0, 0))
    core_sheet = Image.new("RGBA", (cell * 2, cell * 2), (0, 0, 0, 0))

    specs = [
        # (grid_x, grid_y, angle, sx, sy, flip_x, flip_y, seed, double_cross)
        (0, 0, 4.0, 1.04, 1.12, False, False, 11, False),    # 0: wide sweep crescent (Skill I + wide cut)
        (1, 0, -40.0, 1.06, 0.72, False, False, 23, False),  # 1: downward steep slash (Skill L 1)
        (0, 1, 36.0, 1.06, 0.72, True, False, 37, False),    # 2: upward counter slash (Skill L 2)
        (1, 1, 18.0, 1.04, 0.88, False, False, 53, True),    # 3: double cross finisher (Skill L 3 / U dash)
    ]

    for gx, gy, ang, sx, sy, fx, fy, seed, dbl in specs:
        ink_c, core_c = make_ink_and_core_cell(stroke, cell, ang, sx, sy, fx, fy, seed, dbl)
        ink_sheet.alpha_composite(ink_c, (gx * cell, gy * cell))
        core_sheet.alpha_composite(core_c, (gx * cell, gy * cell))

    ink_path = ROOT / "assets/vfx/xuanyan_ink_slashes.png"
    core_path = ROOT / "assets/vfx/xuanyan_ink_cores.png"
    ink_sheet.save(ink_path)
    core_sheet.save(core_path)
    return ink_path, core_path


def recolor_burst_sheet(
    src_path: Path,
    out_path: Path,
    mode: str,
) -> Path:
    """Convert sunfall_burst 4x2 frames into bold sumi-e ink + accent VFX sheets."""
    src = Image.open(src_path).convert("RGBA")
    cols, rows = 4, 2
    sw, sh = src.size
    cw, ch = sw // cols, sh // rows
    out_cell = 448
    out_img = Image.new("RGBA", (out_cell * cols, out_cell * rows), (0, 0, 0, 0))

    for r in range(rows):
        for c in range(cols):
            cell_im = src.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
            cell_im = cell_im.resize((out_cell, out_cell), Image.Resampling.LANCZOS)
            arr = np.array(cell_im).astype(np.float32) / 255.0
            a = arr[..., 3]
            lum = 0.299 * arr[..., 0] + 0.587 * arr[..., 1] + 0.114 * arr[..., 2]

            # Build dilated black sumi-e ink halo wrapping every flame plume
            alpha_l = Image.fromarray(np.clip(a * 255.0, 0, 255).astype(np.uint8), "L")
            halo_alpha = np.array(alpha_l.filter(ImageFilter.MaxFilter(size=13)).filter(ImageFilter.GaussianBlur(radius=2.0))).astype(np.float32) / 255.0
            ink_a = np.clip(np.maximum(halo_alpha, a) * 1.35, 0.0, 1.0) ** 0.78

            # Inner core mask = brightest ~40% of the burst energy
            core_t = np.clip((lum - 0.42) / 0.45, 0.0, 1.0) * a
            mid_t = np.clip((lum - 0.24) / 0.32, 0.0, 1.0) * a

            rgba = np.zeros((out_cell, out_cell, 4), dtype=np.float32)
            # Base dark sumi-e ink pigment
            rgba[..., 0] = 0.055
            rgba[..., 1] = 0.048
            rgba[..., 2] = 0.070

            if mode == "awakening_blood_red":
                # Deep sumi-e ink outer flame -> vivid arterial blood-red body -> glowing scarlet core
                rgba[..., 0] = rgba[..., 0] * (1.0 - mid_t) + 0.80 * mid_t + 0.19 * core_t
                rgba[..., 1] = rgba[..., 1] * (1.0 - mid_t) + 0.04 * mid_t + 0.24 * core_t
                rgba[..., 2] = rgba[..., 2] * (1.0 - mid_t) + 0.07 * mid_t + 0.19 * core_t
                rgba[..., 3] = ink_a
            elif mode == "awakening_gold":
                # Deep ink outer flames -> amber fire rim -> blazing pale gold inner pillar
                rgba[..., 0] = rgba[..., 0] * (1.0 - mid_t) + 0.92 * mid_t + 0.08 * core_t
                rgba[..., 1] = rgba[..., 1] * (1.0 - mid_t) + 0.62 * mid_t + 0.34 * core_t
                rgba[..., 2] = rgba[..., 2] * (1.0 - mid_t) + 0.18 * mid_t + 0.55 * core_t
                rgba[..., 3] = ink_a
            else:
                # Plunge O: heavy dramatic ink wave + fierce electric gold-jade edge glint
                rgba[..., 0] = rgba[..., 0] * (1.0 - mid_t * 0.72) + 0.96 * (core_t * 0.85) + 0.32 * (mid_t - core_t).clip(0)
                rgba[..., 1] = rgba[..., 1] * (1.0 - mid_t * 0.72) + 0.88 * (core_t * 0.85) + 0.42 * (mid_t - core_t).clip(0)
                rgba[..., 2] = rgba[..., 2] * (1.0 - mid_t * 0.72) + 0.54 * (core_t * 0.85) + 0.48 * (mid_t - core_t).clip(0)
                rgba[..., 3] = np.clip(ink_a * 1.12, 0.0, 1.0)

            res = Image.fromarray(np.clip(rgba * 255.0, 0, 255).astype(np.uint8), "RGBA")

            # Add flying sumi-e ink droplets around the eruption perimeter
            rng = np.random.default_rng(100 + r * 4 + c)
            draw = ImageDraw.Draw(res)
            ys, xs = np.where(a > 0.25)
            if len(xs) > 30:
                for _ in range(28):
                    idx = int(rng.integers(0, len(xs)))
                    px = float(xs[idx]) + float(rng.normal(0, 26))
                    py = float(ys[idx]) + float(rng.normal(0, 24))
                    rad = float(rng.uniform(2.0, 7.5))
                    if 10 < px < out_cell - 10 and 10 < py < out_cell - 10:
                        draw.ellipse(
                            [px - rad, py - rad, px + rad, py + rad],
                            fill=(14, 12, 18, int(rng.integers(170, 245))),
                        )
            out_img.alpha_composite(res, (c * out_cell, r * out_cell))

    out_img.save(out_path)
    return out_path


def build_wave_sheets() -> tuple[Path, Path]:
    """Extract 2x1 sumi-e crescent sword-qi waves from AI sheet into ink + core RGBA textures."""
    src = Image.open(AI_WAVE_SRC).convert("RGB")
    w, h = src.size
    cell = 512
    ink_sheet = Image.new("RGBA", (cell * 2, cell), (0, 0, 0, 0))
    core_sheet = Image.new("RGBA", (cell * 2, cell), (0, 0, 0, 0))

    halves = [src.crop((0, 0, w // 2, h)), src.crop((w // 2, 0, w, h))]
    for idx, half in enumerate(halves):
        arr = np.array(half).astype(np.float32) / 255.0
        lum = 0.299 * arr[..., 0] + 0.587 * arr[..., 1] + 0.114 * arr[..., 2]
        ys, xs = np.where(lum < 0.78)
        pad = 24
        x0 = max(0, int(xs.min()) - pad)
        y0 = max(0, int(ys.min()) - pad)
        x1 = min(half.width, int(xs.max()) + pad)
        y1 = min(half.height, int(ys.max()) + pad)
        crop = half.crop((x0, y0, x1, y1))

        # Fit cleanly inside 512x512 cell with crisp margins
        cw, ch = crop.size
        scale = min((cell - 32) / max(1, cw), (cell - 32) / max(1, ch))
        nw, nh = max(32, int(cw * scale)), max(32, int(ch * scale))
        crop_resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)
        padded = Image.new("RGB", (cell, cell), (255, 255, 255))
        padded.paste(crop_resized, (cell - 18 - nw, (cell - nh) // 2))

        p_arr = np.array(padded).astype(np.float32) / 255.0
        p_lum = 0.299 * p_arr[..., 0] + 0.587 * p_arr[..., 1] + 0.114 * p_arr[..., 2]

        # Ink layer: deep sumi-e charcoal-black from inverse luminance
        ink_alpha = np.clip((0.90 - p_lum) / 0.58, 0.0, 1.0) ** 0.78
        ink_rgba = np.zeros((cell, cell, 4), dtype=np.uint8)
        ink_rgba[..., 0] = 10
        ink_rgba[..., 1] = 9
        ink_rgba[..., 2] = 14
        ink_rgba[..., 3] = np.clip(ink_alpha * 255.0, 0, 255).astype(np.uint8)
        ink_sheet.alpha_composite(Image.fromarray(ink_rgba, "RGBA"), (idx * cell, 0))

        # Flood-fill exterior white pixels using a tiny barrier dilation so crescent cavity stays enclosed
        barrier = Image.fromarray((p_lum < 0.68).astype(np.uint8) * 255, "L").filter(ImageFilter.MaxFilter(size=9))
        b_arr = np.array(barrier) > 128
        exterior = np.zeros((cell, cell), dtype=bool)
        q: deque[tuple[int, int]] = deque([(0, 0), (cell - 1, 0), (0, cell - 1), (cell - 1, cell - 1)])
        while q:
            cy, cx = q.popleft()
            if cy < 0 or cy >= cell or cx < 0 or cx >= cell:
                continue
            if exterior[cy, cx] or b_arr[cy, cx]:
                continue
            exterior[cy, cx] = True
            q.append((cy - 1, cx))
            q.append((cy + 1, cx))
            q.append((cy, cx - 1))
            q.append((cy, cx + 1))

        interior_bright = (~exterior) & (~b_arr) & (p_lum > 0.86)
        # Keep only the single largest connected bright region (the razor crescent core itself)
        visited = np.zeros_like(interior_bright)
        best_comp: list[tuple[int, int]] = []
        ys_b, xs_b = np.where(interior_bright)
        for sy, sx in zip(ys_b.tolist(), xs_b.tolist()):
            if visited[sy, sx]:
                continue
            comp: list[tuple[int, int]] = []
            cq: deque[tuple[int, int]] = deque([(sy, sx)])
            visited[sy, sx] = True
            while cq:
                ry, rx = cq.popleft()
                comp.append((ry, rx))
                for ny, nx in ((ry - 1, rx), (ry + 1, rx), (ry, rx - 1), (ry, rx + 1)):
                    if 0 <= ny < cell and 0 <= nx < cell and not visited[ny, nx] and interior_bright[ny, nx]:
                        visited[ny, nx] = True
                        cq.append((ny, nx))
            if len(comp) > len(best_comp):
                best_comp = comp
        crescent_only = np.zeros((cell, cell), dtype=np.uint8)
        for ry, rx in best_comp:
            crescent_only[ry, rx] = 255
        core_mask = Image.fromarray(crescent_only, "L")
        core_soft = np.array(core_mask.filter(ImageFilter.MaxFilter(size=5)).filter(ImageFilter.GaussianBlur(radius=2.2))).astype(np.float32) / 255.0
        core_alpha = np.clip(core_soft * 1.25, 0.0, 0.98)
        core_rgba = np.zeros((cell, cell, 4), dtype=np.uint8)
        core_rgba[..., :3] = 255
        core_rgba[..., 3] = np.clip(core_alpha * 255.0, 0, 255).astype(np.uint8)
        core_sheet.alpha_composite(Image.fromarray(core_rgba, "RGBA"), (idx * cell, 0))

    wave_ink_path = ROOT / "assets/vfx/xuanyan_ink_wave.png"
    wave_core_path = ROOT / "assets/vfx/xuanyan_ink_wave_core.png"
    ink_sheet.save(wave_ink_path)
    core_sheet.save(wave_core_path)
    return wave_ink_path, wave_core_path


def render_preview(paths: list[Path]) -> None:
    cols = 2
    rows = math.ceil(len(paths) / cols)
    tile = 420
    canvas = Image.new("RGBA", (tile * cols + 60, tile * rows + 60), (24, 24, 32, 255))
    for i, p in enumerate(paths):
        im = Image.open(p).convert("RGBA")
        bg = Image.new("RGBA", (tile, tile), (36, 46, 44, 255))
        light_strip = Image.new("RGBA", (tile, tile // 2), (218, 206, 178, 255))
        bg.alpha_composite(light_strip, (0, tile // 2))
        thumb = im.copy()
        thumb.thumbnail((tile - 16, tile - 16), Image.Resampling.LANCZOS)
        if "wave_core" in p.name:
            arr = np.array(thumb).astype(np.float32)
            arr[..., 0] *= 0.98
            arr[..., 1] *= 0.16
            arr[..., 2] *= 0.20
            thumb = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
        elif "cores" in p.name:
            arr = np.array(thumb).astype(np.float32)
            arr[..., 0] *= 0.85
            arr[..., 1] *= 0.58
            arr[..., 2] *= 1.0
            thumb = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
        bg.alpha_composite(thumb, ((tile - thumb.width) // 2, (tile - thumb.height) // 2))
        draw = ImageDraw.Draw(bg)
        draw.text((10, 10), p.name, fill=(255, 245, 210, 255))
        gx, gy = i % cols, i // cols
        canvas.alpha_composite(bg, (20 + gx * (tile + 20), 20 + gy * (tile + 20)))

    canvas.convert("RGB").save(PREVIEW_OUT)


def main() -> None:
    p1, p2 = build_slash_sheets()
    p3 = recolor_burst_sheet(BURST_SRC, ROOT / "assets/vfx/xuanyan_ink_burst_h.png", "awakening_blood_red")
    p4 = recolor_burst_sheet(BURST_SRC, ROOT / "assets/vfx/xuanyan_ink_plunge_o.png", "plunge_ink")
    p5, p6 = build_wave_sheets()
    render_preview([p3, p5, p6, p1])
    print("Built sheets:", p1.name, p2.name, p3.name, p4.name, p5.name, p6.name)


if __name__ == "__main__":
    main()
