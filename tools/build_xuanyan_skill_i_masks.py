#!/usr/bin/env python3
"""
Builds per-frame blade+slash masks for Xuanyan's skill_I_03..09 spinning cleave
across travel_clothes, copper_armor, silver_armor, and gold_armor, so in-shader
color tinting turns ONLY the huge blade & slash arc pale purple (liuying_dao)
or pale yellow (yaodeng_dao) without affecting character armor, wraps, or skin.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Dict

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path(r"d:\Godot\lanternbound")
SPRITES = ROOT / "assets" / "characters" / "xuanyan"
MASK_ROOT = SPRITES / "skill_i_masks"
SCRATCH = Path(r"C:\Users\Lbest\.gemini\antigravity\brain\d6613966-cc2f-4f74-95e7-c99cc2a33c83\scratch")

sys.path.insert(0, str(ROOT / "tools"))
import normalize_xuanyan_sprites as nxs

SKILL_I_FRAMES = [f"skill_I_0{i}" for i in range(3, 10)]
OUTFITS = ["travel_clothes", "copper_armor", "silver_armor", "gold_armor"]


def extract_skill_i_mask(arr: np.ndarray, outfit: str, stem: str,
                         torso_ref: tuple | None = None) -> tuple[np.ndarray, tuple]:
    H, W = arr.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    R, G, B, A = arr[..., 0].astype(int), arr[..., 1].astype(int), arr[..., 2].astype(int), arr[..., 3]
    sat = np.maximum(np.maximum(R, G), B) - np.minimum(np.minimum(R, G), B)
    lum = 0.299 * R + 0.587 * G + 0.114 * B
    opaque = A > 15

    # Estimate core character torso/head centroid from warm/skin/hair/clothing pixels
    fb = nxs.detect_face_box(arr)
    if torso_ref is not None:
        cx_body, cy_body = torso_ref
    elif fb is not None:
        cx_body = 0.5 * (fb[0] + fb[2])
        cy_body = fb[3] + 55.0
    else:
        # skill_I_06 back-view: hair cluster in center of silhouette
        hair_est = opaque & ((R - B) >= 10) & (lum < 120) & (sat <= 45)
        if hair_est.sum() >= 100:
            hy, hx = np.where(hair_est)
            cx_body = float(np.median(hx))
            cy_body = float(np.median(hy)) + 50.0
        else:
            cx_body, cy_body = 320.0, 410.0

    # Body-part protections: NEVER tint skin, brown hair, teal sleeves, navy cloth, gold/copper armor, boots, or warm cream leg wraps
    skin = (A > 60) & (R >= 140) & ((R - G) >= 16) & ((G - B) >= 6) & ((G - B) <= 58)
    warm_cloth_hair_gold = (R - B) >= 11  # covers hair, gold/copper armor, warm tan wraps, lantern, brown boots!
    teal_cloth = (G > R + 4) & (B >= R - 2)
    navy_cloth = (B > R + 12) & (sat >= 14) & (lum < 140)

    # Core torso/head/leg bounding ellipse around (cx_body, cy_body):
    # Inner body parts that are neutral/silver inside torso/legs (collar trim, silver chest scales, silver greaves)
    if outfit == "silver_armor":
        # Silver armor scales have slight blue-teal tint (B > R + 5) and sit inside core body ellipse
        silver_scale = (B - R >= 5) & (sat >= 8)
        inner_body = (((xx - cx_body) / 68.0) ** 2 + ((yy - cy_body) / 112.0) ** 2) <= 1.0
        protect_extra = silver_scale | (inner_body & (sat >= 6))
    else:
        # Travel/copper/gold: white collar/belt & inner neutral outlines inside narrow neck/chest zone
        inner_chest = (((xx - cx_body) / 52.0) ** 2 + ((yy - cy_body) / 88.0) ** 2) <= 1.0
        protect_extra = inner_chest & (sat >= 7)

    protect = skin | warm_cloth_hair_gold | teal_cloth | navy_cloth | protect_extra

    # Neutral steel / white slash arc candidate pixels:
    blade_cand = opaque & (~protect) & (sat <= 20) & (lum >= 18)

    # Label connected components: keep components that extend outside torso core (radius > 72px) & have real blade/arc size!
    lbl, n = ndimage.label(blade_cand, structure=np.ones((3, 3)))
    mask = np.zeros((H, W), dtype=bool)
    dist_body = np.hypot(xx - cx_body, (yy - cy_body) * 0.72)
    if n > 0:
        counts = np.bincount(lbl.ravel())
        for cid in range(1, n + 1):
            if counts[cid] < 25:
                continue
            comp = lbl == cid
            max_d = float(dist_body[comp].max())
            # Keep if it reaches outside core body OR is large steel blade piece (>= 220px)
            if max_d >= 74.0 or counts[cid] >= 220:
                mask |= comp

    # Dilate slightly (2px) into dark anti-aliased edge of blade & arc ONLY where NOT protect & opaque
    mask = ndimage.binary_dilation(mask, iterations=2) & opaque & (~protect)
    # Smooth tiny pinholes inside the steel blade (`binary_fill_holes` bounded)
    filled = ndimage.binary_fill_holes(mask) & opaque & (~protect)
    # Only accept holes up to small gaps (never fill whole chest)
    diff = filled & (~mask)
    hl, hn = ndimage.label(diff)
    if hn > 0:
        hc = np.bincount(hl.ravel())
        for cid in range(1, hn + 1):
            if hc[cid] <= 120:
                mask |= (hl == cid)

    return mask, (cx_body, cy_body)


def apply_shader_tint_preview(arr: np.ndarray, mask: np.ndarray, tint_rgb: tuple[float, float, float]) -> np.ndarray:
    """Exact replica of held_weapon.gdshader skill_tint_active blend."""
    out = arr.copy()
    sub = out[..., :3].astype(float) / 255.0
    lum = 0.299 * sub[..., 0] + 0.587 * sub[..., 1] + 0.114 * sub[..., 2]
    weight = np.clip((lum - 0.08) / (0.28 - 0.08), 0.0, 1.0)
    # smoothstep curve
    weight = weight * weight * (3.0 - 2.0 * weight)
    tr, tg, tb = tint_rgb
    scale = (0.48 + (1.06 - 0.48) * lum)[..., None]
    target = np.clip(np.stack([np.full_like(lum, tr), np.full_like(lum, tg), np.full_like(lum, tb)], axis=-1) * scale, 0.0, 1.0)
    colored = sub * (1.0 - weight[..., None]) + target * weight[..., None]
    m = mask & (out[..., 3] > 0)
    sub[m] = colored[m]
    out[..., :3] = np.clip(np.round(sub * 255.0), 0, 255).astype(np.uint8)
    return out


def main() -> None:
    MASK_ROOT.mkdir(parents=True, exist_ok=True)
    # Detect canonical torso center on travel_clothes first so skill_I_06 back view aligns cleanly across armors!
    torso_refs: Dict[str, tuple] = {}
    out_json: Dict[str, dict] = {}

    for outfit in OUTFITS:
        out_json[outfit] = {}
        out_dir = MASK_ROOT / outfit
        out_dir.mkdir(parents=True, exist_ok=True)
        for st in SKILL_I_FRAMES:
            p = SPRITES / (f"{st}.png" if outfit == "travel_clothes" else f"armor/{outfit}/{st}.png")
            arr = np.array(Image.open(p).convert("RGBA"))
            mask, ref = extract_skill_i_mask(arr, outfit, st, torso_refs.get(st) if outfit != "travel_clothes" else None)
            if outfit == "travel_clothes":
                torso_refs[st] = ref
            # Save RGBA mask where Blue channel = 255 on blade/arc (direct pose_mask.b for held_weapon.gdshader!)
            m_arr = np.zeros((arr.shape[0], arr.shape[1], 4), dtype=np.uint8)
            m_arr[mask, 2] = 255
            m_arr[..., 3] = 255
            mp = out_dir / f"{st}.png"
            Image.fromarray(m_arr, "RGBA").save(mp)
            out_json[outfit][st] = mp.relative_to(ROOT).as_posix()

    (ROOT / "data/xuanyan_skill_i_masks.json").write_text(
        json.dumps({"schema_version": 1, "masks": out_json}, indent=2) + "\n", encoding="utf-8"
    )
    print(f"Generated {len(OUTFITS) * len(SKILL_I_FRAMES)} Skill I blade masks and wrote data/xuanyan_skill_i_masks.json")

    # Render full visual comparison preview: pale purple (liuying_dao) & pale yellow (yaodeng_dao) across travel_clothes, silver_armor, gold_armor
    PREVIEW_OUTFITS = ["travel_clothes", "silver_armor", "gold_armor"]
    TINTS = [
        ("liuying", (0.84, 0.72, 0.99)),
        ("yaodeng", (1.00, 0.94, 0.64)),
    ]
    cw, ch = 220, 220
    sheet = Image.new("RGBA", (len(SKILL_I_FRAMES) * cw, len(PREVIEW_OUTFITS) * len(TINTS) * ch), (28, 30, 34, 255))
    draw = ImageDraw.Draw(sheet)
    row = 0
    for outfit in PREVIEW_OUTFITS:
        for tname, trgb in TINTS:
            for col, st in enumerate(SKILL_I_FRAMES):
                p = SPRITES / (f"{st}.png" if outfit == "travel_clothes" else f"armor/{outfit}/{st}.png")
                arr = np.array(Image.open(p).convert("RGBA"))
                m_arr = np.array(Image.open(ROOT / out_json[outfit][st]).convert("RGBA"))
                mask = m_arr[..., 2] > 128
                tinted = Image.fromarray(apply_shader_tint_preview(arr, mask, trgb), "RGBA")
                bb = tinted.getbbox()
                crop = tinted.crop((max(0, bb[0] - 8), max(0, bb[1] - 8), min(tinted.width, bb[2] + 8), min(tinted.height, bb[3] + 8)))
                crop.thumbnail((cw - 10, ch - 22), Image.Resampling.LANCZOS)
                sheet.alpha_composite(crop, (col * cw + (cw - crop.width) // 2, row * ch + 18 + (ch - 20 - crop.height) // 2))
                draw.text((col * cw + 4, row * ch + 2), f"{outfit[:3]}/{st}+{tname[:4]}", fill=(235, 235, 235, 255))
            row += 1
    sheet.save(SCRATCH / "skill_i_tint_preview.png")
    print("Saved skill_i_tint_preview.png")


if __name__ == "__main__":
    main()
