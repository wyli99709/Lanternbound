"""Encode engine-rendered frames as H.264; never edits game artwork.
Optional developer utility requiring OpenCV. The game has no Python dependency.
"""
from pathlib import Path
import cv2


def main():
    directory = Path(__file__).resolve().parents[1] / "validation" / "dragon_skills"
    clips = ("pearl", "jet", "wave", "columns", "dive", "reflection")
    paths = [path for clip in clips for path in sorted(directory.glob(f"{clip}_[0-9][0-9][0-9].png"))]
    if not paths:
        raise SystemExit("Render the Godot preview with --capture first.")
    destination = directory / "dragon_skills_preview.mp4"
    writer = None
    for backend, codec in ((cv2.CAP_MSMF, "H264"), (cv2.CAP_FFMPEG, "avc1")):
        candidate = cv2.VideoWriter(str(destination), backend, cv2.VideoWriter_fourcc(*codec), 15.0, (960, 540))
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
    print(f"{len(paths)} frames / {len(paths)/15:.2f}s / {destination.stat().st_size} bytes")


if __name__ == "__main__":
    main()
