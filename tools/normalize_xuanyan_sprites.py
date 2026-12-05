#!/usr/bin/env python3
"""
Xuanyan sprite matting, enclosed-pocket removal, halo decontamination,
tone/luminance calibration, and head/body scale normalization tool.

1. Slices 2x2 Dreamina sprite sheets using exterior flood-fill matting plus
   topological enclosed-pocket removal (hair gaps, ponytail-shoulder, hilt-waist,
   and slash-arc pockets) while protecting eye sclera, teeth, cream trim, and blade.
2. Applies edge decontamination, alpha tightening, and color bleed padding at native
   resolution BEFORE scaling to eliminate 1-2px gray/white halos on dark backgrounds.
3. Calibrates per-frame character luminance/contrast to the idle_01 baseline so
   all 21 clips (v5 Dreamina + retained v4 skills/hurt) share uniform brightness.
4. Normalizes character scale to 1.00x (standing ~300 px, head ~138 px) onto 512x512
   (locomotion/idle/jump/hurt, pivot [256, 456]) or 768x640 (attacks/skills/recover,
   pivot [384, 576]), and syncs xuanyan_animation.json + asset_manifest.json.
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import numpy as np
from PIL import Image
from scipy import ndimage


ROOT = Path(__file__).resolve().parent.parent
SPRITE_DIR = ROOT / "assets" / "characters" / "xuanyan"
ANIM_JSON = ROOT / "data" / "xuanyan_animation.json"
MANIFEST_JSON = ROOT / "assets" / "asset_manifest.json"

TARGET_HEAD_H = 138.0
WIDE_CLIPS = {
    "attack_1", "attack_2", "attack_3", "attack_air",
    "recover_low_idle", "recover_low_run", "recover_high_idle", "recover_high_run",
    "skill_U", "skill_I", "skill_O", "skill_L", "skill_H",
}

RAISED_ARM_CORE_TARGETS: Dict[str, float] = {
    "skill_U_01": 326.0,
    "skill_U_02": 326.0,
    "skill_H_02": 408.0,
    "skill_H_03": 408.0,
    "skill_H_04": 408.0,
    "skill_H_05": 408.0,
}

# Target luminance anchors (measured from idle_01 baseline)
REF_SKIN_LUM = 186.6
REF_ROBE_LUM = 62.5


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def largest_upper_skin_component(skin_mask: np.ndarray, y_limit: int) -> Tuple[np.ndarray, np.ndarray]:
    sub = skin_mask[:min(skin_mask.shape[0], y_limit), :]
    labeled, n = ndimage.label(sub)
    if n == 0:
        return np.array([], dtype=int), np.array([], dtype=int)
    counts = np.bincount(labeled.ravel())
    counts[0] = 0
    best_lbl = int(np.argmax(counts))
    return np.where(labeled == best_lbl)


def detect_face_box(arr: np.ndarray) -> Optional[Tuple[int, int, int, int]]:
    """Return (fx0, fy0, fx1, fy1) bounding box of the character's face skin."""
    R, G, B, A = arr[:, :, 0].astype(int), arr[:, :, 1].astype(int), arr[:, :, 2].astype(int), arr[:, :, 3]
    sat = np.maximum(np.maximum(R, G), B) - np.minimum(np.minimum(R, G), B)
    core = (A > 180) & (sat > 18) & ((R + G + B) < 700)
    cy, _ = np.where(core)
    if len(cy) == 0:
        return None
    top, bot = int(cy.min()), int(cy.max())
    skin = (A > 180) & (R > 175) & (G > 105) & (G < 225) & (B > 65) & (B < 190) & (R > G + 10) & (G > B + 6)
    fys, fxs = largest_upper_skin_component(skin, top + int(0.55 * (bot - top)))
    if len(fys) < 40:
        return None
    return (int(fxs.min()) - 6, int(fys.min()) - 6, int(fxs.max()) + 6, int(fys.max()) + 6)


def exterior_flood_matte(im: Image.Image, tol: float = 34.0, feather: float = 16.0) -> Tuple[Image.Image, np.ndarray]:
    """Remove solid background from image borders via connected-component labeling."""
    rgba = im.convert("RGBA")
    arr = np.array(rgba, dtype=np.float32)
    rgb = arr[:, :, :3]

    corners = np.concatenate([
        rgb[:12, -12:].reshape(-1, 3),
        rgb[-12:, :12].reshape(-1, 3),
        rgb[-12:, -12:].reshape(-1, 3),
    ], axis=0)
    bg = np.median(corners, axis=0)

    dist = np.linalg.norm(rgb - bg[None, None, :], axis=2)
    is_bg_candidate = dist <= tol

    labeled, _ = ndimage.label(is_bg_candidate)
    border_labels = np.unique(np.concatenate([
        labeled[0, :], labeled[-1, :], labeled[:, 0], labeled[:, -1]
    ]))
    border_labels = border_labels[border_labels > 0]
    visited = np.isin(labeled, border_labels)

    alpha = arr[:, :, 3].copy()
    alpha[visited] = 0.0

    if feather > 0:
        dilated = ndimage.binary_dilation(visited, iterations=2)
        edge = dilated & (~visited)
        edge_dist = dist[edge]
        soft = np.clip((edge_dist - tol * 0.85) / max(1.0, feather), 0.0, 1.0) * 255.0
        alpha[edge] = np.minimum(alpha[edge], soft)

    out = np.dstack([np.clip(rgb, 0, 255), np.clip(alpha, 0, 255)]).astype(np.uint8)
    return Image.fromarray(out, "RGBA"), bg


def remove_enclosed_bg_pockets(
    im: Image.Image,
    bg_rgb: Optional[np.ndarray] = None,
    has_slash_arc: bool = False,
) -> Tuple[Image.Image, int]:
    """
    Detect and remove un-matted background pockets trapped inside closed character loops
    (hair strands, ponytail-to-shoulder, hand/hilt-to-waist, legs, and slash-arc interiors),
    while strictly protecting eye sclera, teeth, warm cream collar/wraps, and metallic blade.
    """
    arr = np.array(im.convert("RGBA"), dtype=np.float32)
    R, G, B, A = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    lum = 0.299 * R + 0.587 * G + 0.114 * B
    sat = np.maximum(np.maximum(R, G), B) - np.minimum(np.minimum(R, G), B)
    warmth = R - B

    face_box = detect_face_box(arr.astype(np.uint8))

    # Candidate background pocket pixels: opaque, bright, very low saturation & low warmth
    # (Cream collar/leg wraps have warmth >= 12 or sat >= 14; neutral gray/white bg has sat <= 13, warmth <= 10)
    if bg_rgb is not None:
        bg_dist = np.linalg.norm(arr[:, :, :3] - bg_rgb[None, None, :], axis=2)
        pocket_cand = (A > 128) & ((bg_dist <= 32.0) | ((lum > 214.0) & (sat <= 12.0) & (warmth <= 10.0)))
    else:
        pocket_cand = (A > 128) & (lum > 214.0) & (sat <= 12.0) & (warmth <= 10.0)

    labeled, n = ndimage.label(pocket_cand)
    if n == 0:
        return im, 0

    counts = np.bincount(labeled.ravel())
    dark_outline = (A > 180) & (lum < 95.0)
    removed_mask = np.zeros(A.shape, dtype=bool)
    removed_px = 0

    for lbl in range(1, n + 1):
        sz = int(counts[lbl])
        if sz < 16:
            continue
        comp = labeled == lbl
        ys, xs = np.where(comp)
        x0, y0, x1, y1 = int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())

        # Protect eye sclera & teeth inside face bounding box
        if face_box is not None:
            fx0, fy0, fx1, fy1 = face_box
            if x0 >= fx0 and x1 <= fx1 and y0 >= fy0 and y1 <= fy1 and sz <= 1200:
                continue

        # Check perimeter neighbors to distinguish trapped background from blade highlight
        dil = ndimage.binary_dilation(comp, iterations=2) & (~comp)
        perim_n = max(1, int(dil.sum()))
        dark_ratio = float((dil & dark_outline).sum()) / perim_n
        trans_ratio = float((dil & (A < 80)).sum()) / perim_n
        flat_std = float(lum[comp].std())

        # Large flat pocket (> 280 px, e.g. enclosed slash-arc pocket or big arm/hilt gap)
        if sz >= 280 and flat_std < 11.0 and (dark_ratio + trans_ratio) > 0.25:
            removed_mask |= comp
            removed_px += sz
            continue

        # Enclosed hair/neck/shoulder/hilt pockets (16..280 px): surrounded mostly by dark outline,
        # NOT a metallic blade highlight (blade highlights sit inside mid-gray blade metal lum 110..200)
        mid_metal_ratio = float((dil & (A > 180) & (lum >= 110.0) & (lum <= 205.0) & (sat <= 16.0)).sum()) / perim_n
        if dark_ratio >= 0.30 and mid_metal_ratio < 0.45 and flat_std < 12.0:
            removed_mask |= comp
            removed_px += sz
            continue

        # Slash-arc attached pockets
        if has_slash_arc and sz >= 120 and flat_std < 9.0 and trans_ratio >= 0.20:
            removed_mask |= comp
            removed_px += sz

    if removed_px > 0:
        # Soften 1px around removed pockets so no jagged edge remains
        arr[removed_mask, 3] = 0.0
        rim = ndimage.binary_dilation(removed_mask, iterations=1) & (~removed_mask) & (A > 0)
        rim_bg = rim & (lum > 185.0) & (sat <= 16.0)
        arr[rim_bg, 3] = np.minimum(arr[rim_bg, 3], 64.0)

    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA"), removed_px


def decontaminate_edges_and_pad(im: Image.Image, bg_rgb: Optional[np.ndarray] = None) -> Image.Image:
    """
    Eliminate 1-2px light-gray/white edge halo at native resolution and pad transparent
    border RGB with nearest dark outline color so bilinear sampling never bleeds white.
    """
    arr = np.array(im.convert("RGBA"), dtype=np.float32)
    R, G, B, A = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    lum = 0.299 * R + 0.587 * G + 0.114 * B
    sat = np.maximum(np.maximum(R, G), B) - np.minimum(np.minimum(R, G), B)

    if bg_rgb is None:
        bg_rgb = np.array([235.0, 235.0, 235.0], dtype=np.float32)

    # 1. Strip wispy low-alpha outer fringe (alpha < 48) and pale gray fringe adjacent to transparent
    outer_trans = A < 20.0
    near_trans = ndimage.binary_dilation(outer_trans, iterations=2) & (~outer_trans)
    pale_fringe = near_trans & (A < 215.0) & (lum > 145.0) & (sat < 22.0)
    arr[pale_fringe, 3] = 0.0
    arr[arr[:, :, 3] < 48.0, 3] = 0.0

    # 2. Unblend semi-transparent edge pixels against bg_rgb and tighten alpha S-curve
    A = arr[:, :, 3]
    semi = (A >= 48.0) & (A < 245.0)
    if semi.any():
        a_norm = np.clip(A[semi] / 255.0, 0.25, 1.0)[:, None]
        arr[semi, :3] = np.clip((arr[semi, :3] - bg_rgb[None, :] * (1.0 - a_norm)) / a_norm, 0.0, 255.0)
        # Tighten soft edge alpha slightly to crisp up dark ink outlines
        arr[semi, 3] = np.clip((A[semi] - 32.0) * (255.0 / 213.0), 0.0, 255.0)

    # 3. Color-pad 1px transparent border with nearest opaque neighbor RGB (prevents white/gray bleed)
    opaque = arr[:, :, 3] > 180.0
    if opaque.any():
        _, indices = ndimage.distance_transform_edt(~opaque, return_indices=True)
        pad_ring = ndimage.binary_dilation(arr[:, :, 3] > 0, iterations=2) & (arr[:, :, 3] == 0.0)
        py, px = np.where(pad_ring)
        arr[py, px, :3] = arr[indices[0, py, px], indices[1, py, px], :3]

    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def calibrate_tone(im: Image.Image, target_skin: float, target_robe: float) -> Image.Image:
    """
    Match character body luminance/contrast to idle_01 baseline so there is zero
    bright/dark flickering between clips or frames.
    """
    arr = np.array(im.convert("RGBA"), dtype=np.float32)
    R, G, B, A = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    lum = 0.299 * R + 0.587 * G + 0.114 * B

    skin = (A > 200) & (R > 165) & (G > 95) & (G < 225) & (B > 60) & (B < 190) & (R > G + 12) & (G > B + 8)
    robe = (A > 200) & (B > R + 6) & (lum >= 30) & (lum <= 115)

    cur_skin = float(lum[skin].mean()) if skin.sum() > 50 else target_skin
    cur_robe = float(lum[robe].mean()) if robe.sum() > 50 else target_robe

    # Solve gentle linear luminance curve mapping (cur_robe -> target_robe, cur_skin -> target_skin)
    if abs(cur_skin - cur_robe) > 30.0:
        gain = (target_skin - target_robe) / (cur_skin - cur_robe)
        gain = float(np.clip(gain, 0.90, 1.15))
        lift = target_skin - gain * cur_skin
        lift = float(np.clip(lift, -10.0, 14.0))
    else:
        gain = float(np.clip(target_skin / max(1.0, cur_skin), 0.92, 1.12))
        lift = 0.0

    if abs(gain - 1.0) < 0.012 and abs(lift) < 1.2:
        return im

    # Apply luminance scale smoothly to opaque character body pixels (keep pure highlights crisp)
    fg = A > 10
    old_l = np.maximum(lum[fg], 1e-3)
    new_l = np.clip(old_l * gain + lift, 0.0, 255.0)
    # Blend toward original at very dark outlines (< 30) and pure white (> 235)
    weight = np.clip((old_l - 20.0) / 35.0, 0.0, 1.0) * np.clip((245.0 - old_l) / 25.0, 0.0, 1.0)
    ratio = 1.0 + weight * ((new_l / old_l) - 1.0)
    arr[fg, :3] = np.clip(arr[fg, :3] * ratio[:, None], 0.0, 255.0)

    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def keep_main_character_cluster(im: Image.Image) -> Image.Image:
    """Drop tiny disconnected corner artifacts (e.g. AI watermark) and detached floor shadows."""
    arr = np.array(im.convert("RGBA"))
    a = arr[:, :, 3] > 20
    labeled, n = ndimage.label(a, structure=np.ones((3, 3), dtype=int))
    if n == 0:
        return im

    counts = np.bincount(labeled.ravel())
    counts[0] = 0
    main_lbl = int(np.argmax(counts))
    main_size = int(counts[main_lbl])
    main_max_y = int(np.where(labeled == main_lbl)[0].max())

    keep = np.zeros_like(a)
    for lbl in range(1, n + 1):
        sz = int(counts[lbl])
        if sz < max(300, int(main_size * 0.012)):
            continue
        ys = np.where(labeled == lbl)[0]
        if int(ys.min()) > main_max_y + 12 and sz < main_size * 0.25:
            continue
        keep |= (labeled == lbl)

    arr[~keep, 3] = 0
    return Image.fromarray(arr, "RGBA")


def slice_2x2_grid(sheet_path: Path, has_slash_arc: bool = False) -> List[Image.Image]:
    """Slice a 2x2 sprite grid, matte, remove enclosed pockets, and decontaminate edges."""
    im = Image.open(sheet_path).convert("RGBA")
    w, h = im.size
    mx, my = w // 2, h // 2
    pad = 8
    boxes = [
        (pad, pad, mx - pad, my - pad),
        (mx + pad, pad, w - pad, my - pad),
        (pad, my + pad, mx - pad, h - pad),
        (mx + pad, my + pad, w - pad, h - pad),
    ]
    cells = []
    for idx, b in enumerate(boxes):
        cell = im.crop(b)
        if idx == 0:
            carr = np.array(cell)
            corners = np.median(carr[:16, -16:, :3].reshape(-1, 3), axis=0)
            carr[:85, :95, :3] = corners.astype(np.uint8)
            cell = Image.fromarray(carr, "RGBA")
        matted, bg_rgb = exterior_flood_matte(cell, tol=34.0, feather=16.0)
        cleaned = keep_main_character_cluster(matted)
        cleaned, _ = remove_enclosed_bg_pockets(cleaned, bg_rgb=bg_rgb, has_slash_arc=has_slash_arc)
        cleaned = decontaminate_edges_and_pad(cleaned, bg_rgb=bg_rgb)
        cells.append(cleaned)
    return cells


def find_interior_holes(alpha_arr: np.ndarray) -> np.ndarray:
    opaque = alpha_arr >= 128
    filled = ndimage.binary_fill_holes(opaque)
    return filled & (~opaque)


def measure_character_metrics(im: Image.Image) -> Dict[str, float]:
    """Measure character core bounding box and head/face metrics (ignoring slash arcs)."""
    arr = np.array(im.convert("RGBA"))
    R, G, B, A = arr[:, :, 0].astype(int), arr[:, :, 1].astype(int), arr[:, :, 2].astype(int), arr[:, :, 3]
    sat = np.maximum(np.maximum(R, G), B) - np.minimum(np.minimum(R, G), B)
    core = (A > 180) & (sat > 18) & ((R + G + B) < 700)
    cy, cx = np.where(core)
    if len(cy) == 0:
        ys, xs = np.where(A > 128)
        return {
            "top": float(ys.min()), "bot": float(ys.max()),
            "core_h": float(ys.max() - ys.min() + 1), "cx": float(np.median(xs)),
            "head_h": TARGET_HEAD_H, "face_cx": float(np.median(xs)), "face_cy": float(ys.min() + 80),
        }
    top, bot = int(cy.min()), int(cy.max())
    core_cx = float(np.median(cx))

    skin = (A > 180) & (R > 175) & (G > 105) & (G < 225) & (B > 65) & (B < 190) & (R > G + 10) & (G > B + 6)
    fys, fxs = largest_upper_skin_component(skin, top + int(0.55 * (bot - top)))
    head_h = TARGET_HEAD_H
    face_cx, face_cy = core_cx, float(top + 70)
    if len(fys) > 50:
        head_h = float(int(fys.max()) - top + 1)
        face_cx = float(np.median(fxs))
        face_cy = float(np.median(fys))

    return {
        "top": float(top),
        "bot": float(bot),
        "core_h": float(bot - top + 1),
        "cx": core_cx,
        "head_h": head_h,
        "face_cx": face_cx,
        "face_cy": face_cy,
    }


def repair_face_holes(im: Image.Image) -> Tuple[Image.Image, int]:
    """Fill enclosed transparent holes inside the face/eye region with opaque warm white."""
    arr = np.array(im.convert("RGBA"))
    R, G, B, A = arr[:, :, 0].astype(int), arr[:, :, 1].astype(int), arr[:, :, 2].astype(int), arr[:, :, 3]
    holes = find_interior_holes(A)
    if not holes.any():
        return im, 0

    face_box = detect_face_box(arr)
    if face_box is None:
        return im, 0
    fx0, fy0, fx1, fy1 = face_box
    fx0, fy0 = max(0, fx0), max(0, fy0)
    fx1, fy1 = min(arr.shape[1] - 1, fx1), min(arr.shape[0] - 1, fy1)

    sub_holes = holes[fy0:fy1 + 1, fx0:fx1 + 1]
    labeled, n = ndimage.label(sub_holes)
    if n == 0:
        return im, 0

    counts = np.bincount(labeled.ravel())
    filled = 0
    for lbl in range(1, n + 1):
        if 1 <= counts[lbl] <= 900:
            mask = labeled == lbl
            arr[fy0:fy1 + 1, fx0:fx1 + 1][mask] = [250, 246, 240, 255]
            filled += int(counts[lbl])

    return Image.fromarray(arr, "RGBA"), filled


def place_normalized(
    im: Image.Image,
    scale: float,
    canvas_size: Tuple[int, int],
    pivot: Tuple[int, int],
    airborne: bool = False,
) -> Image.Image:
    """Scale character cleanly and anchor onto target canvas at `pivot`."""
    if abs(scale - 1.0) > 0.01:
        nw = max(1, int(round(im.width * scale)))
        nh = max(1, int(round(im.height * scale)))
        scaled = im.resize((nw, nh), Image.LANCZOS)
    else:
        scaled = im.copy()

    m = measure_character_metrics(scaled)
    canvas = Image.new("RGBA", canvas_size, (0, 0, 0, 0))
    px, py = pivot

    dx = int(round(px - m["cx"]))
    dy = int(round((py - 28) - m["bot"])) if airborne else int(round(py - m["bot"]))

    if m["top"] + dy < 4:
        dy = int(round(4 - m["top"]))
    if m["bot"] + dy > canvas_size[1] - 4:
        dy = int(round((canvas_size[1] - 4) - m["bot"]))

    canvas.alpha_composite(scaled, (dx, dy))
    return canvas


def uniform_grid_scale(cells: List[Image.Image], target_head_h: float) -> List[Image.Image]:
    head_hs = [measure_character_metrics(c)["head_h"] for c in cells]
    ref_hh = min(head_hs)
    s = target_head_h / max(75.0, ref_hh)
    out = []
    for c in cells:
        nw = max(1, int(round(c.width * s)))
        nh = max(1, int(round(c.height * s)))
        out.append(c.resize((nw, nh), Image.LANCZOS))
    return out


def load_run_video_frames(run_dir: Path) -> List[Image.Image]:
    """Load 12-frame alternating left/right stride run cycle (f_022..f_033) and clean each frame."""
    frames: List[Image.Image] = []
    for idx in range(22, 34):
        im = Image.open(run_dir / f"f_{idx:03d}.png").convert("RGBA")
        matted, bg_rgb = exterior_flood_matte(im, tol=34.0, feather=16.0)
        cleaned = keep_main_character_cluster(matted)
        cleaned, _ = remove_enclosed_bg_pockets(cleaned, bg_rgb=bg_rgb, has_slash_arc=False)
        cleaned = decontaminate_edges_and_pad(cleaned, bg_rgb=bg_rgb)
        frames.append(cleaned)
    # Use median head_h across the 12 frames so leaning frames don't over-scale the run cycle
    head_hs = [measure_character_metrics(c)["head_h"] for c in frames]
    ref_hh = float(np.median(head_hs))
    s = 142.0 / max(75.0, ref_hh)
    return [c.resize((max(1, int(round(c.width * s))), max(1, int(round(c.height * s)))), Image.LANCZOS) for c in frames]


def import_dreamina_grids(grid_dir: Path) -> Dict[str, Image.Image]:
    """Slice all Dreamina 2x2 grids (and 12-frame alternating run cycle), clean, and map to Xuanyan frames."""
    idle_c = uniform_grid_scale(slice_2x2_grid(grid_dir / "idle_grid.png"), 148.0)
    run_seq = load_run_video_frames(grid_dir / "run_frames")
    jf_c = uniform_grid_scale(slice_2x2_grid(grid_dir / "jump_first_fixed_grid.png"), 142.0)
    js_c = uniform_grid_scale(slice_2x2_grid(grid_dir / "jump_second_grid.png"), 140.0)
    a1_c = uniform_grid_scale(slice_2x2_grid(grid_dir / "attack_1_grid.png", has_slash_arc=True), 138.0)
    a2_c = uniform_grid_scale(slice_2x2_grid(grid_dir / "attack_2_grid.png", has_slash_arc=True), 138.0)
    a3_c = uniform_grid_scale(slice_2x2_grid(grid_dir / "attack_3_grid.png", has_slash_arc=True), 140.0)
    aa_c = uniform_grid_scale(slice_2x2_grid(grid_dir / "attack_air_grid.png", has_slash_arc=True), 138.0)

    mapping: Dict[str, Image.Image] = {
        "idle_01": idle_c[0],
        "idle_02": idle_c[1],
        "idle_03": idle_c[2],
        "idle_04": idle_c[3],
        "start_run_01": idle_c[0],
        "start_run_02": run_seq[0],
        "start_run_03": run_seq[1],
        "stop_run_01": run_seq[11],
        "stop_run_02": idle_c[2],
        "stop_run_03": idle_c[0],
        "hurt_ground_06": idle_c[0],
        "recover_low_idle_01": a1_c[3],
        "recover_low_idle_02": idle_c[2],
        "recover_low_idle_03": idle_c[0],
        "recover_low_run_01": a1_c[3],
        "recover_low_run_02": run_seq[0],
        "recover_low_run_03": run_seq[1],
        "recover_high_idle_01": a2_c[3],
        "recover_high_idle_02": idle_c[2],
        "recover_high_idle_03": idle_c[0],
        "recover_high_run_01": a2_c[3],
        "recover_high_run_02": run_seq[0],
        "recover_high_run_03": run_seq[1],
        "skill_H_06": idle_c[0],
        "jump_first_01": jf_c[0],
        "jump_first_02": jf_c[1],
        "jump_first_03": jf_c[1],
        "jump_first_04": jf_c[2],
        "jump_first_05": jf_c[2],
        "jump_first_06": jf_c[3],
        "jump_first_07": jf_c[0],
        "jump_first_08": idle_c[0],
        "jump_second_01": js_c[0],
        "jump_second_02": js_c[1],
        "jump_second_03": js_c[1],
        "jump_second_04": js_c[2],
        "jump_second_05": js_c[2],
        "jump_second_06": js_c[3],
        "jump_second_07": jf_c[0],
        "jump_second_08": idle_c[0],
        "attack_1_01": a1_c[0],
        "attack_1_02": a1_c[0],
        "attack_1_03": a1_c[1],
        "attack_1_04": a1_c[1],
        "attack_1_05": a1_c[2],
        "attack_1_06": a1_c[2],
        "attack_1_07": a1_c[3],
        "attack_1_08": a1_c[3],
        "attack_2_01": a2_c[0],
        "attack_2_02": a2_c[0],
        "attack_2_03": a2_c[1],
        "attack_2_04": a2_c[1],
        "attack_2_05": a2_c[2],
        "attack_2_06": a2_c[2],
        "attack_2_07": a2_c[3],
        "attack_2_08": a2_c[3],
        "attack_3_01": a3_c[0],
        "attack_3_02": a3_c[0],
        "attack_3_03": a3_c[1],
        "attack_3_04": a3_c[1],
        "attack_3_05": a3_c[1],
        "attack_3_06": a3_c[2],
        "attack_3_07": a3_c[2],
        "attack_3_08": a3_c[2],
        "attack_3_09": a3_c[3],
        "attack_3_10": a3_c[3],
        "attack_air_01": aa_c[0],
        "attack_air_02": aa_c[0],
        "attack_air_03": aa_c[1],
        "attack_air_04": aa_c[1],
        "attack_air_05": aa_c[2],
        "attack_air_06": aa_c[2],
        "attack_air_07": aa_c[3],
        "attack_air_08": aa_c[3],
        # Also refresh skill_H_01 and skill_L_05 which previously shared old attack_3 frames
        "skill_H_01": a3_c[0],
        "skill_L_01": run_seq[0],
        "skill_L_05": a3_c[3],
    }
    for i, r_im in enumerate(run_seq, start=1):
        mapping[f"run_{i:02d}"] = r_im
    return mapping


def main() -> None:
    parser = argparse.ArgumentParser(description="Normalize Xuanyan sprites, remove pockets/halos, and calibrate tone.")
    parser.add_argument("--dreamina-dir", type=Path, default=None, help="Directory with 2x2 Dreamina grids.")
    parser.add_argument("--dry-run", action="store_true", help="Report metrics without writing files.")
    args = parser.parse_args()

    with ANIM_JSON.open("r", encoding="utf-8") as f:
        anim = json.load(f)

    dreamina_frames: Dict[str, Image.Image] = {}
    if args.dreamina_dir is not None:
        print(f"Importing Dreamina 2x2 grids from {args.dreamina_dir}...")
        dreamina_frames = import_dreamina_grids(args.dreamina_dir)
        print(f"Mapped {len(dreamina_frames)} Dreamina frame slots.")

    total_pockets_removed = 0
    total_face_filled = 0
    processed: Dict[str, Tuple[int, int]] = {}

    for clip, info in anim["clips"].items():
        wide = clip in WIDE_CLIPS
        canvas_size = (768, 640) if wide else (512, 512)
        pivot = (384, 576) if wide else (256, 456)
        airborne = clip in {"jump_first", "jump_second", "attack_air", "hurt_air", "skill_O"}
        has_slash = clip in {"attack_1", "attack_2", "attack_3", "attack_air", "skill_I"}

        for fr in info["frames"]:
            p = SPRITE_DIR / f"{fr}.png"
            if fr in dreamina_frames:
                im = dreamina_frames[fr].copy()
                scale = 1.0
            else:
                im = Image.open(p).convert("RGBA")
                im, filled = repair_face_holes(im)
                total_face_filled += filled
                im, rem = remove_enclosed_bg_pockets(im, bg_rgb=None, has_slash_arc=has_slash)
                total_pockets_removed += rem
                im = decontaminate_edges_and_pad(im, bg_rgb=None)
                m = measure_character_metrics(im)
                if fr in RAISED_ARM_CORE_TARGETS:
                    scale = RAISED_ARM_CORE_TARGETS[fr] / max(120.0, m["core_h"])
                else:
                    raw_scale = TARGET_HEAD_H / max(75.0, m["head_h"])
                    scale = float(np.clip(raw_scale, 1.00, 1.25))
                if abs(scale - 1.0) < 0.03:
                    scale = 1.0

            im = calibrate_tone(im, REF_SKIN_LUM, REF_ROBE_LUM)
            norm = place_normalized(im, scale, canvas_size, pivot, airborne=airborne)
            processed[fr] = canvas_size
            if not args.dry_run:
                norm.save(p)
        if not args.dry_run:
            info["pivot_px"] = list(pivot)
            info["source_revision"] = "v5_chibi2head_dreamina_normalized_clean"

    if not args.dry_run:
        idle01 = Image.open(SPRITE_DIR / "idle_01.png").convert("RGBA")
        im_m = measure_character_metrics(idle01)
        fx, fy = int(round(im_m["face_cx"])), int(round(im_m["face_cy"]))
        anim["portrait_region_px"] = [max(0, fx - 96), max(0, fy - 96), 192, 192]
        with ANIM_JSON.open("w", encoding="utf-8") as f:
            json.dump(anim, f, indent=2, ensure_ascii=False)
            f.write("\n")

        with MANIFEST_JSON.open("r", encoding="utf-8") as f:
            manifest = json.load(f)
        xy = manifest["actors"]["xuanyan"]
        xy["anchor_px"] = [256, 456]
        for fr, sz in processed.items():
            fp = SPRITE_DIR / f"{fr}.png"
            if fr in xy["frames"]:
                xy["frames"][fr]["size_px"] = list(sz)
                xy["frames"][fr]["sha256"] = sha256_file(fp)
        aliases = {
            "idle": "idle_01",
            "run_1": "run_01",
            "jump": "jump_first_02",
            "hurt": "hurt_ground_01",
        }
        for alias, target in aliases.items():
            xy["frames"][alias] = dict(xy["frames"][target])
        with MANIFEST_JSON.open("w", encoding="utf-8") as f:
            json.dump(manifest, f, indent=2, ensure_ascii=False)
            f.write("\n")

    print(f"Processed {len(processed)} frames. Face-holes filled: {total_face_filled}, enclosed bg pocket px removed: {total_pockets_removed}")


if __name__ == "__main__":
    main()
