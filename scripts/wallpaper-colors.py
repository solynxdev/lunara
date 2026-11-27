#!/usr/bin/env python3
import colorsys
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

from lunara_paths import CACHE_DIR

EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".avif", ".mp4", ".webm"}
HUE_LIMITS = ((15, "red"), (43, "orange"), (70, "yellow"), (165, "green"),
              (255, "blue"), (311, "purple"), (355, "pink"), (360, "red"))


def bucket(pixels: bytes) -> str:
    votes: dict[str, float] = {}
    total = len(pixels) // 3
    for red, green, blue in zip(pixels[::3], pixels[1::3], pixels[2::3]):
        hue, saturation, value = colorsys.rgb_to_hsv(red / 255, green / 255, blue / 255)
        if saturation < 0.16 or value < 0.10:
            continue
        name = next(name for limit, name in HUE_LIMITS if hue * 360 < limit)
        votes[name] = votes.get(name, 0) + saturation * value
    if not votes or sum(votes.values()) < total * 0.065:
        return "monochrome"
    return max(votes, key=votes.get)


def sample(path: Path) -> str:
    result = subprocess.run([
        "ffmpeg", "-nostdin", "-v", "error", "-protocol_whitelist", "file",
        "-threads", "1", "-filter_threads", "1", "-i", str(path),
        "-map", "0:v:0", "-frames:v", "1", "-vf", "scale=24:24:flags=area",
        "-pix_fmt", "rgb24", "-f", "rawvideo", "-"
    ], capture_output=True, timeout=5, check=True)
    return bucket(result.stdout) if result.stdout else "unknown"


def index(directory: Path) -> dict[str, str]:
    cache_path = CACHE_DIR / "wallpaper-colors-v1.json"
    try:
        cached = json.loads(cache_path.read_text())
    except (OSError, ValueError):
        cached = {}
    if not isinstance(cached, dict):
        cached = {}
    directory_key = str(directory)
    previous = cached.get(directory_key, {})
    if not isinstance(previous, dict):
        previous = {}
    entries = {}
    for base, _, files in os.walk(directory):
        for name in files:
            path = Path(base) / name
            if path.suffix.lower() not in EXTENSIONS:
                continue
            key = str(path)
            try:
                stat = path.stat()
                version = [stat.st_mtime_ns, stat.st_size]
                saved = previous.get(key)
                if isinstance(saved, list) and len(saved) == 3 and saved[:2] == version:
                    entries[key] = saved
                    continue
                entries[key] = [*version, sample(path)]
            except (OSError, subprocess.SubprocessError):
                entries[key] = [0, 0, "unknown"]

    cached[directory_key] = entries
    cache_path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", dir=cache_path.parent, delete=False) as handle:
        temporary = Path(handle.name)
        try:
            json.dump(cached, handle)
            handle.close()
            temporary.replace(cache_path)
        finally:
            temporary.unlink(missing_ok=True)
    return {path: result[2] for path, result in entries.items()}


if __name__ == "__main__":
    print(json.dumps(index(Path(sys.argv[1]))))
