"""Cache a stable still image for a local wallpaper video."""
import hashlib
import os
from pathlib import Path
import subprocess
import sys
import tempfile


def poster_for(source: Path) -> Path:
    source = source.resolve(strict=True)
    metadata = source.stat()
    key = hashlib.sha256(
        os.fsencode(source) + f"\0{metadata.st_size}\0{metadata.st_mtime_ns}\0v1".encode()
    ).hexdigest()
    cache = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache")
    directory = cache / "lunara" / "wallpaper-posters"
    directory.mkdir(parents=True, exist_ok=True)
    destination = directory / f"{key}.png"
    if destination.is_file():
        return destination
    with tempfile.NamedTemporaryFile(dir=directory, suffix=".png", delete=False) as handle:
        temporary = Path(handle.name)
    try:
        subprocess.run([
            "ffmpeg", "-nostdin", "-v", "error", "-y", "-threads", "2",
            "-protocol_whitelist", "file", "-i", str(source), "-map", "0:V:0",
            "-an", "-sn", "-frames:v", "1", "-filter_threads", "1",
            "-vf", "scale=w='min(iw,2560)':h='min(ih,1440)':force_original_aspect_ratio=decrease:flags=lanczos",
            "-threads", "1", "-update", "1", str(temporary)
        ], check=True, timeout=20)
        if not temporary.stat().st_size:
            raise ValueError("No video frame could be decoded")
        temporary.replace(destination)
        return destination
    finally:
        temporary.unlink(missing_ok=True)


if __name__ == "__main__":
    try:
        print(poster_for(Path(sys.argv[1])))
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        sys.exit(str(error))
