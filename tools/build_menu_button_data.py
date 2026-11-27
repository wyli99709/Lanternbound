"""Build the integrated menu manifest without changing any image pixels.

Three original atlas cuts are authoritative. Four complete painted replacements
use separately measured face anchors; never rebuild these as shared-frame icons.
"""
from pathlib import Path
import hashlib
import json
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
IDS = ["equipment", "skills", "camp", "tasks", "achievements", "shop", "codex"]
ORIGINALS = {"skills": 3, "camp": 1, "shop": 2}
REDRAWN = {
    "equipment": {"face_y": 540, "text_x": 1100, "face_bounds": [710, 350, 760, 384]},
    "tasks": {"face_y": 480, "text_x": 1115, "face_bounds": [735, 265, 735, 440]},
    "achievements": {"face_y": 540, "text_x": 1100, "face_bounds": [710, 350, 760, 384]},
    "codex": {"face_y": 565, "text_x": 1110, "face_bounds": [715, 375, 735, 390]},
}
ORIGINAL_FACES = {"skills": [230, 145, 245, 140], "camp": [230, 94, 265, 132], "shop": [230, 94, 245, 132]}


def digest(path):
    return hashlib.sha256((ROOT / path).read_bytes()).hexdigest()


old = json.loads((ROOT / "data/field_plaques.json").read_text(encoding="utf-8-sig"))
buttons = {}
for name in IDS:
    if name in ORIGINALS:
        source = old["buttons"][ORIGINALS[name]]
        buttons[name] = {
            "kind": "original_atlas", "path": old["texture"],
            "region": source["region"], "face_y": source["face_y"] - source["region"][1],
            "text_x": source["text_x"], "face_bounds": ORIGINAL_FACES[name],
            "sha256": digest(old["texture"]),
        }
    else:
        path = f"art/menu_buttons_v4/{name}.png"
        image = Image.open(ROOT / path).convert("RGBA")
        assert image.getchannel("A").getextrema()[0] == 0, f"Missing transparency: {name}"
        buttons[name] = {
            "kind": "redrawn_integrated", "path": path,
            "region": [0, 0, *image.size], **REDRAWN[name], "sha256": digest(path),
        }
    height = buttons[name]["face_bounds"][3] * 145 / buttons[name]["region"][3]
    assert 54 <= height <= 65, f"Painted plaque height differs from original scale: {name}"

data = {
    "background": "assets/menu/shanhai_daylight_background.png",
    "layout": {
        "button_size": [178, 145], "art_height": 145, "face_baseline": 76,
        "title_y": 80, "subtitle_y": 101, "title_size": 19, "subtitle_size": 12,
    },
    "buttons": buttons,
}
(ROOT / "data/menu_ui.json").write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(json.dumps({"preserved": list(ORIGINALS), "redrawn": list(REDRAWN), "complete_paintings": len(buttons)}))
