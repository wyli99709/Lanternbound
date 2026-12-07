#!/usr/bin/env python3
"""
Generate Xuanyan pose annotations for held_weapon.gd and export
data/xuanyan_weapon_visuals.json plus data/weapon_visuals.json updates.
"""
from __future__ import annotations

import hashlib
import json
import math
import os
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
SPRITES = ROOT / "assets" / "characters" / "xuanyan"
WEAPON_VISUALS = ROOT / "data" / "weapon_visuals.json"
XUANYAN_WEAPON_VISUALS = ROOT / "data" / "xuanyan_weapon_visuals.json"

SMEAR_SKIP = {
    "skill_I_03", "skill_I_04", "skill_I_05", "skill_I_06",
    "skill_I_07", "skill_I_08", "skill_I_09",
}

# Explicit manual overrides where auto-fit needs exact hand placement, z-order, or flip side.
POSE_OVERRIDES: Dict[str, dict] = {
    "attack_1_03": {
        "grip": [448, 412],
        "direction": [0.989, -0.145],
        "flip": False,
        "foreshorten": 1.04,
        "erase": [[[474, 397], [658, 370], [658, 396], [476, 418]]],
        "hands_box": [428, 394, 470, 430],
    },
    "attack_1_05": {
        "grip": [450, 412],
        "direction": [0.989, -0.145],
        "flip": False,
        "foreshorten": 1.04,
        "erase": [[[476, 397], [658, 370], [658, 396], [478, 418]]],
        "hands_box": [430, 394, 472, 430],
    },
    "attack_2_03": {
        "grip": [452, 366],
        "direction": [0.76, -0.65],
        "flip": False,
        "foreshorten": 1.04,
        "erase": [[[482, 336], [636, 206], [642, 224], [496, 355]]],
        "hands_box": [434, 348, 474, 386],
    },
    "attack_3_03": {
        "grip": [480, 412],
        "direction": [0.996, 0.085],
        "flip": False,
        "foreshorten": 0.85,
        "erase": [[[504, 403], [622, 413], [622, 436], [504, 424]]],
        "hands_box": [460, 394, 502, 432],
    },
    "run_05": {"flip": True},
    "run_08": {"flip": True},
    "hurt_air_04": {"flip": True},
    "jump_second_06": {"flip": True},
    "attack_2_07": {"flip": False, "hands_box": [322, 286, 358, 322]},
    "skill_I_01": {
        "grip": [450, 444],
        "direction": [-0.992, 0.125],
        "flip": True,
        "behind": True,
        "foreshorten": 1.32,
        "hands_box": [430, 424, 466, 462],
    },
    "skill_I_02": {
        "grip": [446, 444],
        "direction": [-0.992, 0.125],
        "flip": True,
        "behind": True,
        "foreshorten": 1.32,
        "hands_box": [426, 424, 464, 462],
    },
    "skill_U_03": {"flip": False, "foreshorten": 0.78},
    "skill_U_04": {
        "grip": [304, 345],
        "direction": [-0.955, -0.296],
        "flip": False,
        "foreshorten": 0.80,
        "hands_box": [286, 326, 326, 364],
    },
    "skill_U_05": {
        "grip": [456, 390],
        "direction": [0.47, -0.883],
        "flip": False,
        "foreshorten": 1.00,
        "hands_box": [440, 372, 474, 408],
    },
    "skill_O_01": {
        "grip": [302, 356],
        "direction": [0.34, 0.94],
        "flip": True,
        "foreshorten": 0.92,
        "hands_box": [286, 340, 320, 374],
    },
    "skill_O_04": {
        "grip": [428, 326],
        "direction": [0.02, -0.9998],
        "flip": False,
        "foreshorten": 0.95,
        "hands_box": [408, 306, 448, 346],
    },
}

DAO_ITEMS = {
    "songyan_dao": {"tip": [53, 77], "butt": [1108, 1159], "grip": [786, 842],
                    "length": 237, "width_ratio": 0.90, "reverse_across": True},
    "liuying_dao": {"tip": [234, 19], "butt": [50, 202], "grip": [76, 178], "length": 225, "width_ratio": 0.90},
    "yaodeng_dao": {"tip": [232, 19], "butt": [44, 212], "grip": [70, 184], "length": 230, "width_ratio": 0.90},
}


def extract_contour_polygon(mask: np.ndarray) -> List[List[int]]:
    ys, xs = np.where(mask)
    if len(ys) < 4:
        return []
    pts = np.column_stack([xs, ys]).astype(float)
    mean = pts.mean(axis=0)
    cov = np.cov((pts - mean).T)
    evals, evecs = np.linalg.eigh(cov)
    axis = evecs[:, 1]
    across = evecs[:, 0]
    u = (pts - mean) @ axis
    v = (pts - mean) @ across
    u_min, u_max = u.min(), u.max()
    bins = max(4, min(14, int((u_max - u_min) / 14.0)))
    edges = np.linspace(u_min, u_max, bins + 1)
    top_pts, bot_pts = [], []
    for i in range(bins):
        m = (u >= edges[i] - 1.5) & (u <= edges[i + 1] + 1.5)
        if not m.any():
            continue
        uc = float(u[m].mean())
        if i == 0:
            uc -= 4.0
        elif i == bins - 1:
            uc += 5.0
        vmax = float(v[m].max()) + 4.5
        vmin = float(v[m].min()) - 4.5
        p_top = mean + axis * uc + across * vmax
        p_bot = mean + axis * uc + across * vmin
        top_pts.append([int(round(p_top[0])), int(round(p_top[1]))])
        bot_pts.append([int(round(p_bot[0])), int(round(p_bot[1]))])
    return top_pts + list(reversed(bot_pts))


def analyze_frame(name: str) -> Optional[dict]:
    im = Image.open(SPRITES / f"{name}.png").convert("RGBA")
    arr = np.array(im)
    H, W = arr.shape[:2]
    R, G, B, A = arr[:, :, 0].astype(int), arr[:, :, 1].astype(int), arr[:, :, 2].astype(int), arr[:, :, 3]
    sat = np.maximum(np.maximum(R, G), B) - np.minimum(np.minimum(R, G), B)
    lum = 0.299 * R + 0.587 * G + 0.114 * B

    skin = (A > 180) & (R > 165) & (G > 95) & (G < 225) & (B > 60) & (B < 185) & (R > G + 12) & (G > B + 6)
    steel = (A > 180) & (sat <= 20) & (lum >= 82) & (lum <= 232) & (B >= R - 7)

    lbl, n = ndimage.label(steel, structure=np.ones((3, 3)))
    if n == 0:
        return None
    best = None
    best_score = -1.0
    for cid in range(1, n + 1):
        ys, xs = np.where(lbl == cid)
        if len(ys) < 75:
            continue
        pts = np.column_stack([xs, ys]).astype(float)
        mean = pts.mean(axis=0)
        cov = np.cov((pts - mean).T)
        evals, evecs = np.linalg.eigh(cov)
        major = math.sqrt(max(evals[1], 1.0)) * 3.5
        minor = math.sqrt(max(evals[0], 1.0)) * 3.5
        elong = major / max(minor, 1.0)
        if elong < 1.8:
            continue
        sc = len(ys) * min(elong, 6.0)
        if sc > best_score:
            best_score = sc
            best = (cid, pts, mean, evecs[:, 1])
    if best is None:
        return None

    cid, pts, mean, axis = best
    blade_mask = lbl == cid
    proj = (pts - mean) @ axis
    p_min = pts[np.argmin(proj)]
    p_max = pts[np.argmax(proj)]

    skin_ys, skin_xs = np.where(skin)
    skin_pts = np.column_stack([skin_xs, skin_ys]).astype(float)
    d_min = np.sqrt(((skin_pts - p_min) ** 2).sum(axis=1)).min()
    d_max = np.sqrt(((skin_pts - p_max) ** 2).sum(axis=1)).min()
    base_pt, tip_pt = (p_min, p_max) if d_min <= d_max else (p_max, p_min)

    direction = tip_pt - base_pt
    length = float(np.linalg.norm(direction))
    direction /= max(length, 1.0)

    dist_to_base = np.sqrt(((skin_pts - base_pt) ** 2).sum(axis=1))
    near_skin = skin_pts[dist_to_base < 28]
    grip_pt = near_skin.mean(axis=0) if len(near_skin) > 8 else (base_pt - direction * 12.0)

    vec = tip_pt - grip_pt
    vlen = float(np.linalg.norm(vec))
    if vlen > 20:
        direction = vec / vlen

    across = np.array([-direction[1], direction[0]])
    signed_perp = (pts - mean) @ across
    bright_pos = lum[blade_mask][signed_perp >= 1.2].mean() if (signed_perp >= 1.2).any() else 0.0
    bright_neg = lum[blade_mask][signed_perp <= -1.2].mean() if (signed_perp <= -1.2).any() else 0.0
    flip = bool(bright_neg > bright_pos)

    non_blade_body = (A > 180) & (~blade_mask) & (
        skin
        | ((R > G + 10) & (B < R - 10) & (lum > 70))
        | ((B > R + 6) & (sat > 12))
    )
    dilated = ndimage.binary_dilation(blade_mask, iterations=6)
    erase_mask = (dilated & (~non_blade_body) & (A > 20)) | blade_mask

    ov = POSE_OVERRIDES.get(name, {})
    if "grip" in ov:
        grip_pt = np.array(ov["grip"], dtype=float)
    if "direction" in ov:
        dvec = np.array(ov["direction"], dtype=float)
        direction = dvec / np.linalg.norm(dvec)
    if "flip" in ov:
        flip = bool(ov["flip"])

    foreshorten = ov.get("foreshorten", round(min(1.04, max(0.76, vlen / 185.0)), 3))
    behind = bool(ov.get("behind", False))

    if "hands_box" in ov:
        hx0, hy0, hx1, hy1 = ov["hands_box"]
        hands_poly = [[hx0, hy0], [hx1, hy0], [hx1, hy1], [hx0, hy1]]
    else:
        yy, xx = np.ogrid[:H, :W]
        near_grip = ((xx - grip_pt[0]) ** 2 + (yy - grip_pt[1]) ** 2) <= (19 ** 2)
        hys, hxs = np.where(near_grip & skin)
        if len(hys) > 5:
            hx0, hy0, hx1, hy1 = int(hxs.min()) - 4, int(hys.min()) - 4, int(hxs.max()) + 4, int(hys.max()) + 4
            hands_poly = [[hx0, hy0], [hx1, hy0], [hx1, hy1], [hx0, hy1]]
        else:
            gx, gy = int(grip_pt[0]), int(grip_pt[1])
            hands_poly = [[gx - 13, gy - 13], [gx + 13, gy - 13], [gx + 13, gy + 13], [gx - 13, gy + 13]]

    erase_poly = ov.get("erase") if "erase" in ov else ([extract_contour_polygon(erase_mask)] if len(erase_mask.nonzero()[0]) else [])

    entry = {
        "grip": [round(float(grip_pt[0]), 1), round(float(grip_pt[1]), 1)],
        "direction": [round(float(direction[0]), 4), round(float(direction[1]), 4)],
        "flip": flip,
        "foreshorten": foreshorten,
        "erase": erase_poly if erase_poly else [],
        "hands": [hands_poly],
    }
    if behind:
        entry["behind"] = True
    return entry


def main() -> None:
    files = sorted(f for f in os.listdir(SPRITES) if f.endswith(".png"))
    groups: Dict[str, List[str]] = {}
    for f in files:
        h = hashlib.md5((SPRITES / f).read_bytes()).hexdigest()
        groups.setdefault(h, []).append(f[:-4])

    poses: Dict[str, dict] = {}
    aliases: Dict[str, str] = {}
    for frames in groups.values():
        rep = frames[0]
        if rep in SMEAR_SKIP:
            continue
        data = analyze_frame(rep)
        if data is None:
            raise RuntimeError(f"Failed to analyze {rep}")
        poses[rep] = data
        for f in frames:
            if f != rep:
                aliases[f] = rep

    # Register Xuanyan blades into weapon_visuals.json
    wv = json.loads(WEAPON_VISUALS.read_text(encoding="utf-8"))
    for k, v in DAO_ITEMS.items():
        wv["items"][k] = v
    WEAPON_VISUALS.write_text(json.dumps(wv, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    xwv = {
        "schema_version": 1,
        "character_id": "xuanyan",
        "poses": poses,
        "aliases": aliases,
    }
    XUANYAN_WEAPON_VISUALS.write_text(json.dumps(xwv, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Wrote {len(poses)} canonical poses and {len(aliases)} aliases to {XUANYAN_WEAPON_VISUALS}")


if __name__ == "__main__":
    main()
