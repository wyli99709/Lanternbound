#!/usr/bin/env python3
"""
Slice, matte, tone-stabilize, scale-align, and export Dreamina Xuanyan armor
frames (copper_armor, silver_armor, gold_armor) into assets/characters/xuanyan/armor/
and data/xuanyan_armor_skins.json.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import normalize_xuanyan_sprites as nxs

SPRITES = ROOT / "assets" / "characters" / "xuanyan"
ARMOR_DIR = SPRITES / "armor"
OUT_JSON = ROOT / "data" / "xuanyan_armor_skins.json"

SCRATCH = Path(r"C:\Users\Lbest\.gemini\antigravity\brain\d6613966-cc2f-4f74-95e7-c99cc2a33c83\scratch")
MANIFEST_FILE = SCRATCH / "armor_grid_manifest.json"
DREAMINA_OUT = SCRATCH / "armor_outputs"

ARMORS = ["copper_armor", "silver_armor", "gold_armor"]
SMEAR_FRAMES = {
    "attack_1_03", "attack_1_05", "attack_2_03", "attack_3_03",
    "skill_I_03", "skill_I_04", "skill_I_05", "skill_I_06",
    "skill_I_07", "skill_I_08", "skill_I_09",
    "skill_O_02", "skill_O_03", "skill_O_05",
}


def strip_corner_badge(im: Image.Image) -> Image.Image:
    """Clear small disconnected AI badge in top-left corner of quadrant 0."""
    arr = np.array(im.convert("RGBA"))
    sub = arr[:96, :96]
    # Any pixel far from pure white
    non_white = (sub[:, :, :3].min(axis=2) < 244)
    lbl, n = ndimage.label(non_white)
    if n > 0:
        counts = np.bincount(lbl.ravel())
        for cid in range(1, n + 1):
            ys, xs = np.where(lbl == cid)
            # Only wipe small isolated marks tucked inside top-left [0..82, 0..82] not touching bottom/right of 96x96 box
            if counts[cid] < 900 and xs.max() < 86 and ys.max() < 86:
                arr[ys, xs, :3] = 255
                arr[ys, xs, 3] = 255
    return Image.fromarray(arr, "RGBA")


def calibrate_skin_only(im: Image.Image, target_skin: float = nxs.REF_SKIN_LUM) -> Image.Image:
    """Gentle skin luminance normalization so armor tones stay vivid while faces never flicker."""
    arr = np.array(im.convert("RGBA"), dtype=np.float32)
    R, G, B, A = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    lum = 0.299 * R + 0.587 * G + 0.114 * B
    skin = (A > 200) & (R > 160) & (G > 95) & (G < 228) & (B > 60) & (B < 192) & (R > G + 10) & (G > B + 6)
    if skin.sum() > 80:
        cur = float(np.median(lum[skin]))
        if 115.0 < cur < 235.0:
            gain = float(np.clip(target_skin / cur, 0.93, 1.07))
            opaque = A > 0
            arr[opaque, :3] = np.clip(arr[opaque, :3] * gain, 0.0, 255.0)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def remove_stray_dust(im: Image.Image) -> Image.Image:
    """Strip tiny disconnected edge specks (< 45px) and bright neutral enclosed gaps."""
    arr = np.array(im.convert("RGBA"))
    A = arr[:, :, 3]
    lbl, n = ndimage.label(A > 20, structure=np.ones((3, 3)))
    if n > 1:
        counts = np.bincount(lbl.ravel())
        main_lbl = int(np.argmax(counts[1:]) + 1)
        for cid in range(1, n + 1):
            if cid != main_lbl and counts[cid] < 55:
                arr[lbl == cid, 3] = 0
    # Secondary enclosed bright pocket pass for pale/cream white gaps between armor tassets, lantern, & leg
    R, G, B, A = arr[:, :, 0].astype(float), arr[:, :, 1].astype(float), arr[:, :, 2].astype(float), arr[:, :, 3]
    lum = 0.299 * R + 0.587 * G + 0.114 * B
    min_rgb = np.minimum(np.minimum(R, G), B)
    sat = np.maximum(np.maximum(R, G), B) - min_rgb
    cand = (A > 120) & (((lum > 224.0) & (sat <= 24.0)) | (min_rgb >= 212.0))
    plbl, pn = ndimage.label(cand)
    if pn > 0:
        face_box = nxs.detect_face_box(arr)
        pcounts = np.bincount(plbl.ravel())
        dark_edge = (A > 180) & (lum < 105.0)
        for pid in range(1, pn + 1):
            sz = int(pcounts[pid])
            if sz < 16 or sz > 2500:
                continue
            comp = plbl == pid
            ys, xs = np.where(comp)
            x0, y0, x1, y1 = int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())
            if face_box is not None:
                fx0, fy0, fx1, fy1 = face_box
                if x0 >= fx0 and x1 <= fx1 and y0 >= fy0 and y1 <= fy1 and sz <= 1200:
                    continue
            dil = ndimage.binary_dilation(comp, iterations=2) & (~comp)
            perim_n = max(1, int(dil.sum()))
            dark_ratio = float((dil & dark_edge).sum()) / perim_n
            trans_ratio = float((dil & (A < 80)).sum()) / perim_n
            # Flat white/pale-cream pocket bounded by dark outlines or outer transparency
            if float(lum[comp].std()) < 16.0 and (dark_ratio + trans_ratio) > 0.24 and y0 > (arr.shape[0] * 0.42):
                arr[comp, 3] = 0
    return Image.fromarray(arr, "RGBA")


def align_to_base(matted: Image.Image, base: Image.Image) -> Image.Image:
    """Scale and position matted armor sprite so head, shoulders, and feet match the base sprite 1:1."""
    W, H = base.size
    ob = base.getbbox()
    mb = matted.getbbox()
    if ob is None or mb is None:
        return base.copy()

    o_w, o_h = ob[2] - ob[0], ob[3] - ob[1]
    m_w, m_h = mb[2] - mb[0], mb[3] - mb[1]

    # Primary vertical height ratio; nudge subtly using detected face height when reliable
    scale = float(o_h) / max(1.0, float(m_h))
    m_crop = matted.crop(mb)
    o_face = nxs.detect_face_box(np.array(base))
    m_face = nxs.detect_face_box(np.array(m_crop))
    if o_face is not None and m_face is not None:
        of_h = max(1, o_face[3] - o_face[1])
        mf_h = max(1, m_face[3] - m_face[1])
        face_scale = float(of_h) / float(mf_h)
        # Blend 45% face_scale when consistent (avoids drifting if shoulder/pauldron raises bbox slightly)
        if 0.85 <= (face_scale / scale) <= 1.18:
            scale = 0.55 * scale + 0.45 * face_scale

    nw = max(1, int(round(m_w * scale)))
    nh = max(1, int(round(m_h * scale)))
    resized = m_crop.resize((nw, nh), Image.Resampling.LANCZOS)

    # Align bottom foot centroid horizontally, and bottom edge vertically
    oarr = np.array(base)
    marr = np.array(resized)
    _, oxs = np.where((oarr[:, :, 3] > 180) & (np.arange(H)[:, None] >= ob[3] - max(6, int(0.12 * o_h))))
    _, mxs = np.where((marr[:, :, 3] > 180) & (np.arange(nh)[:, None] >= nh - max(6, int(0.12 * nh))))
    o_foot_x = float(oxs.mean()) if len(oxs) else (ob[0] + ob[2]) * 0.5
    m_foot_x = float(mxs.mean()) if len(mxs) else nw * 0.5

    dx = int(round(o_foot_x - m_foot_x))
    dy = ob[3] - nh
    # Clamp safely inside canvas if slightly oversized
    dx = max(0, min(W - nw, dx)) if nw <= W else 0
    dy = max(0, min(H - nh, dy)) if nh <= H else 0

    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # Crop if resized slightly exceeded canvas in extreme rare cases
    if nw > W or nh > H:
        resized = resized.crop((0, 0, min(nw, W), min(nh, H)))
    out.alpha_composite(resized, (dx, dy))
    return out


def build_all_aliases() -> Dict[str, str]:
    import hashlib
    groups: Dict[str, List[str]] = {}
    for p in sorted(SPRITES.glob("*.png")):
        h = hashlib.md5(p.read_bytes()).hexdigest()
        groups.setdefault(h, []).append(p.stem)
    aliases: Dict[str, str] = {}
    for frames in groups.values():
        canon = frames[0]
        for fr in frames:
            if fr != canon:
                aliases[fr] = canon
    return aliases


def process_all() -> None:
    manifest = json.loads(MANIFEST_FILE.read_text(encoding="utf-8"))
    skins_data = {
        "schema_version": 1,
        "character_id": "xuanyan",
        "rendering": "full_body_frame_replacement",
        "aliases": build_all_aliases(),
        "items": {},
    }

    for armor in ARMORS:
        armor_out_dir = ARMOR_DIR / armor
        armor_out_dir.mkdir(parents=True, exist_ok=True)
        frames_map: Dict[str, dict] = {}
        count = 0

        for entry in manifest:
            grid_path = DREAMINA_OUT / armor / entry["grid"]
            if not grid_path.exists():
                continue
            sheet = Image.open(grid_path).convert("RGBA")
            W, H = sheet.size
            hw, hh = W // 2, H // 2
            boxes = [(0, 0, hw, hh), (hw, 0, W, hh), (0, hh, hw, H), (hw, hh, W, H)]

            for qi, cell in enumerate(entry["cells"]):
                canon = cell["canon"]
                qim = sheet.crop(boxes[qi])
                if qi == 0:
                    qim = strip_corner_badge(qim)
                matted, bg_rgb = nxs.exterior_flood_matte(qim, tol=30.0, feather=14.0)
                matted, _ = nxs.remove_enclosed_bg_pockets(
                    matted, bg_rgb=bg_rgb, has_slash_arc=(canon in SMEAR_FRAMES)
                )
                matted = nxs.decontaminate_edges_and_pad(matted, bg_rgb=bg_rgb)
                matted = calibrate_skin_only(matted)
                matted = remove_stray_dust(matted)

                base = Image.open(SPRITES / f"{canon}.png").convert("RGBA")
                final = align_to_base(matted, base)

                out_png = armor_out_dir / f"{canon}.png"
                final.save(out_png)
                rel_path = f"assets/characters/xuanyan/armor/{armor}/{canon}.png"
                frames_map[canon] = {"path": rel_path, "unarmed": False}
                count += 1

        skins_data["items"][armor] = {
            "frames": frames_map,
        }
        print(f"{armor}: built {count} frames")

    OUT_JSON.write_text(json.dumps(skins_data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Wrote {OUT_JSON}")


if __name__ == "__main__":
    process_all()
