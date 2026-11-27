#!/usr/bin/env python3
"""Normalize the chosen Shuangzhi atlases. Requires Pillow."""

import argparse
import hashlib
import json
from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parents[1]
SOURCE_DIR = Path("art/characters/shuangzhi")
FRAME_DIR = Path("assets/characters/shuangzhi")
CANVAS = (512, 512)
ANCHOR = (256, 456)
WORLD_SCALE = 0.5
CELL_WIDTH = 256
SOURCE_SIZE = (1536, 1024)
PORTRAIT_CROP = (88, 9, 185, 106)

# The standing height and the head/torso proportions of the three atlases
# differ. Keep one scale per atlas so the figure never resizes between frames.
SOURCES = {
    "base": (
        "source_atlas_v2.png",
        1.39,
        "2eb629fab41776a207bea6ba524bbe4665e6173a010a68da9d8546752edbc8d1",
    ),
    "hurt": (
        "hurt_atlas.png",
        1.23,
        "f6732c5c5559e094ce4ced41f6076958858c3c2c94f5efda1ae1931edf1d8c36",
    ),
    "air_shoot": (
        "air_shoot_atlas.png",
        1.27,
        "09955933e5178b5dba2fd683174b9ec3ea2e9d830d93ab0d12c80a6856a13a5d",
    ),
}


@dataclass(frozen=True)
class Clip:
    source: str
    row_y: int
    height: int
    pivots: tuple[tuple[int, int], ...]
    release_point: tuple[int, int] | None = None


# Pivots are given in cell pixels. Align the body horizontally using the hip
# line. Plant contact frames at their soles and preserve the lifted leg
# silhouettes in the aerial frames. The jump pivots remove the atlas's baked
# vertical trajectory so the game physics owns the character's motion.
CLIPS = {
    "idle": Clip("base", 0, 256, ((146, 242), (146, 242), (146, 241), (146, 242), (146, 242), (146, 242))),
    "run": Clip("base", 256, 256, ((139, 233), (144, 234), (152, 220), (139, 234), (140, 234), (150, 223))),
    "jump": Clip("base", 496, 272, ((140, 255), (147, 255), (149, 215), (146, 199), (146, 245), (137, 255))),
    "shoot": Clip(
        "base", 768, 256, ((117, 245), (115, 245), (115, 245), (108, 245), (108, 245), (114, 245)), (202, 94)
    ),
    "hurt_light": Clip(
        "hurt", 0, 341, ((147, 301), (146, 301), (147, 301), (137, 301), (143, 301), (147, 301))
    ),
    "hurt_heavy": Clip(
        "hurt", 341, 341, ((145, 299), (144, 299), (148, 299), (129, 299), (141, 299), (147, 299))
    ),
    "hurt_air": Clip(
        "hurt", 682, 342, ((149, 302), (154, 294), (150, 281), (142, 304), (147, 312), (148, 316))
    ),
    "shoot_air_up": Clip(
        "air_shoot", 0, 512, ((142, 400), (138, 394), (141, 390), (135, 383), (135, 382), (141, 388)), (217, 239)
    ),
    "shoot_air_down": Clip(
        "air_shoot", 512, 512, ((143, 397), (139, 400), (138, 402), (134, 409), (134, 408), (140, 399)), (222, 222)
    ),
}


@dataclass(frozen=True)
class Placement:
    crop: tuple[int, int, int, int]
    size: tuple[int, int]
    offset: tuple[int, int]

    def map_point(self, point: tuple[int, int]) -> tuple[int, int]:
        x, y = point
        left, top, right, bottom = self.crop
        return (
            self.offset[0] + round((x - left) * self.size[0] / (right - left)),
            self.offset[1] + round((y - top) * self.size[1] / (bottom - top)),
        )


def normalize(cell: Image.Image, pivot: tuple[int, int], scale: float) -> tuple[Image.Image, Placement]:
    # Trim the empty margins using the alpha silhouette plus a small border.
    # Keep the original alpha values inside the crop, including antialiasing.
    bbox = cell.getchannel("A").point(lambda alpha: 255 if alpha >= 24 else 0).getbbox()
    if bbox is None:
        raise ValueError("An atlas cell has no visible alpha.")
    left, top, right, bottom = bbox
    crop = (max(0, left - 3), max(0, top - 3), min(cell.width, right + 3), min(cell.height, bottom + 3))
    left, top, right, bottom = crop
    width, height = right - left, bottom - top
    size = (round(width * scale), round(height * scale))
    offset = (
        ANCHOR[0] - round((pivot[0] - left) * size[0] / width),
        ANCHOR[1] - round((pivot[1] - top) * size[1] / height),
    )
    if min(offset) < 0 or offset[0] + size[0] > CANVAS[0] or offset[1] + size[1] > CANVAS[1]:
        raise ValueError(f"Frame exceeds the runtime canvas at {offset}, size {size}.")
    piece = cell.crop(crop).resize(size, Image.Resampling.LANCZOS)
    frame = Image.new("RGBA", CANVAS)
    frame.paste(piece, offset)
    if frame.getbbox() is None:
        raise ValueError("A normalized frame is fully transparent.")
    return frame, Placement(crop, size, offset)


def read_atlases() -> dict[str, Image.Image]:
    atlases = {}
    for source, (filename, _scale, sha256) in SOURCES.items():
        path = ROOT / SOURCE_DIR / filename
        if hashlib.sha256(path.read_bytes()).hexdigest() != sha256:
            raise ValueError(f"Unexpected atlas SHA-256: {path}")
        with Image.open(path) as image:
            if image.size != SOURCE_SIZE or image.mode != "RGBA":
                raise ValueError(f"Expected {SOURCE_SIZE} RGBA: {path}")
            atlases[source] = image.copy()
    return atlases


def write_json(relative: Path, value: dict) -> None:
    (ROOT / relative).write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def build_frames() -> tuple[dict, dict[str, Image.Image]]:
    atlases = read_atlases()
    (ROOT / FRAME_DIR).mkdir(parents=True, exist_ok=True)
    animation = {
        "schema_version": 1,
        "character_id": "shuangzhi",
        "canvas_px": CANVAS,
        "anchor_px": ANCHOR,
        "world_scale": WORLD_SCALE,
        "sources": {
            source: {"path": (SOURCE_DIR / filename).as_posix(), "size_px": SOURCE_SIZE, "sha256": sha, "scale": scale}
            for source, (filename, scale, sha) in SOURCES.items()
        },
        "clips": {},
        "frames": {},
    }
    frames = {}
    for name, clip in CLIPS.items():
        atlas = atlases[clip.source]
        scale = SOURCES[clip.source][1]
        clip_data = {"frames": []}
        animation["clips"][name] = clip_data
        for index, pivot in enumerate(clip.pivots):
            x = CELL_WIDTH * index
            y = clip.row_y
            cell = atlas.crop((x, y, x + CELL_WIDTH, y + clip.height))
            key = f"{name}_{index + 1:02d}"
            path = FRAME_DIR / f"{key}.png"
            frame, placement = normalize(cell, pivot, scale)
            frame.save(ROOT / path, optimize=True)
            frames[key] = frame
            clip_data["frames"].append(key)
            animation["frames"][key] = {
                "path": path.as_posix(),
                "source": clip.source,
                "source_rect": (x, y, CELL_WIDTH, clip.height),
                "source_pivot": pivot,
                "trim_box_px": placement.crop,
                "size_px": placement.size,
                "offset_px": placement.offset,
                "alpha_bounds_px": frame.getbbox(),
            }
            if index == 4 and clip.release_point is not None:
                clip_data["release_point_px"] = placement.map_point(clip.release_point)
            if key == "idle_01":
                left, top = placement.map_point(PORTRAIT_CROP[:2])
                right, bottom = placement.map_point(PORTRAIT_CROP[2:])
                portrait_path = FRAME_DIR / "portrait.png"
                frame.crop((left, top, right, bottom)).save(ROOT / portrait_path, optimize=True)
                animation["portrait"] = {
                    "frame": key,
                    "region_px": (left, top, right - left, bottom - top),
                    "path": "res://" + portrait_path.as_posix(),
                }

    animation["clips"]["idle"]["seconds_per_frame"] = 0.35
    animation["clips"]["run"]["distance_per_frame"] = 19
    animation["clips"]["run"]["footstep_frames"] = [0, 3]
    animation["clips"]["jump"]["landing_seconds"] = 0.12
    animation["aliases"] = {
        "idle": "idle_01",
        "jump": "jump_03",
        "hurt": "hurt_light_01",
        **{f"run_{i}": f"run_{i:02d}" for i in range(1, 7)},
    }
    if len(frames) != 54:
        raise ValueError(f"Expected 54 runtime frames, got {len(frames)}.")
    return animation, frames


def update_manifest(animation: dict) -> None:
    manifest_path = Path("assets/asset_manifest.json")
    manifest = json.loads((ROOT / manifest_path).read_text(encoding="utf-8"))
    paths = {key: {"path": frame["path"]} for key, frame in animation["frames"].items()}
    for alias, key in animation["aliases"].items():
        paths[alias] = paths[key]
    manifest["actors"]["shuangzhi"] = {
        "canvas_px": CANVAS,
        "anchor_px": ANCHOR,
        "world_scale": WORLD_SCALE,
        "frames": paths,
    }
    write_json(manifest_path, manifest)


def write_preview(directory: Path, frames: dict[str, Image.Image]) -> None:
    """Cycle all nine rendered clips on a common, visible foot baseline."""
    directory.mkdir(parents=True, exist_ok=True)
    pages = []
    for index in range(1, 7):
        page = Image.new("RGB", (3 * 256, 3 * 258), "#222b37")
        draw = ImageDraw.Draw(page)
        for row, clip in enumerate(CLIPS):
            x, y = row % 3 * 256, row // 3 * 258
            draw.rectangle((x, y, x + 255, y + 257), fill="#344151", outline="#505e6d")
            draw.line((x + 10, y + 228, x + 245, y + 228), fill="#d4b985")
            frame = frames[f"{clip}_{index:02d}"].resize((256, 256), Image.Resampling.LANCZOS)
            page.paste(frame, (x, y), frame)
            draw.text((x + 10, y + 10), f"{clip} {index}/6", fill="white")
        pages.append(page)
    pages[0].save(
        directory / "shuangzhi_runtime_frames.gif",
        save_all=True,
        append_images=pages[1:],
        duration=130,
        loop=0,
    )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--preview-dir", type=Path, help="Write an optional GIF overview of the runtime frames.")
    args = parser.parse_args()
    animation, frames = build_frames()
    write_json(Path("data/shuangzhi_animation.json"), animation)
    update_manifest(animation)
    if args.preview_dir:
        write_preview(args.preview_dir, frames)
    print(f"Exported {len(frames)} non-empty RGBA frames and a portrait.")


if __name__ == "__main__":
    main()
