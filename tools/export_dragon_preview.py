"""Encode engine-rendered frames as H.264; never edits game artwork.
Optional developer utility requiring OpenCV. The game has no Python dependency.
"""
from pathlib import Path
import sys
import cv2


def main():
    directory = Path(__file__).resolve().parents[1] / "validation" / "dragon_skills_v2"
    clips = ("pearl", "jet", "wave", "columns", "dive", "reflection")
    paths = [path for clip in clips for path in sorted(directory.glob(f"{clip}_[0-9][0-9][0-9].png"))]
    if not paths:
        raise SystemExit("Render the Godot preview with --capture first.")
    destination = directory / "dragon_skills_v2_preview.mp4"
    writer = None
    for backend, codec in ((cv2.CAP_MSMF, "H264"), (cv2.CAP_FFMPEG, "avc1")):
        candidate = cv2.VideoWriter(str(destination), backend, cv2.VideoWriter_fourcc(*codec), 30.0, (960, 540))
        if candidate.isOpened():
            writer = candidate
            break
        candidate.release()
    if writer is None:
        raise SystemExit("No H.264 encoder is available; use the live Godot preview.")
    try:
        for path in paths:
            frame = cv2.imread(str(path))
            if frame is None:
                raise RuntimeError(f"Cannot read {path}")
            writer.write(cv2.resize(frame, (960, 540), interpolation=cv2.INTER_AREA))
    finally:
        writer.release()
    print(destination)
    print(f"{len(paths)} frames / {len(paths)/30:.2f}s / {destination.stat().st_size} bytes")


def comparison():
    directory = Path(__file__).resolve().parents[1] / "validation"
    old = cv2.VideoCapture(str(directory / "dragon_skills" / "dragon_skills_preview.mp4"))
    new = cv2.VideoCapture(str(directory / "dragon_skills_v2" / "dragon_skills_v2_preview.mp4"))
    if not old.isOpened() or not new.isOpened():
        raise SystemExit("Both V1 and V2 recordings are needed for a comparison.")
    destination = directory / "dragon_skills_v2" / "dragon_v1_v2_comparison.mp4"
    fps = new.get(cv2.CAP_PROP_FPS)
    ratio = old.get(cv2.CAP_PROP_FPS) / fps
    writer = cv2.VideoWriter(str(destination), cv2.CAP_MSMF, cv2.VideoWriter_fourcc(*"H264"), fps, (1280, 384))
    if not writer.isOpened():
        raise SystemExit("The H.264 comparison encoder could not start.")
    old_index = -1
    previous = None
    try:
        for index in range(int(new.get(cv2.CAP_PROP_FRAME_COUNT))):
            ok, after = new.read()
            if not ok:
                raise RuntimeError("V2 recording ended unexpectedly.")
            wanted = int(index * ratio)
            while old_index < wanted:
                ok, previous = old.read()
                if not ok:
                    raise RuntimeError("V1 recording ended unexpectedly.")
                old_index += 1
            row = cv2.hconcat([cv2.resize(previous, (640, 360)), cv2.resize(after, (640, 360))])
            frame = cv2.copyMakeBorder(row, 24, 0, 0, 0, cv2.BORDER_CONSTANT, value=(24, 17, 12))
            cv2.putText(frame, "V1 / BEFORE", (16, 17), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (220, 220, 220), 1, cv2.LINE_AA)
            cv2.putText(frame, "V2 / AFTER", (656, 17), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (125, 224, 255), 1, cv2.LINE_AA)
            writer.write(frame)
    finally:
        old.release()
        new.release()
        writer.release()
    print(destination)
    print(f"Comparison / {destination.stat().st_size} bytes")


if __name__ == "__main__":
    comparison() if "--compare-only" in sys.argv else main()
