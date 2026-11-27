import fcntl
import json
import os
import sys
from pathlib import Path
from tempfile import NamedTemporaryFile


def write_atomic(path: Path, data: bytes, mode: int) -> None:
    with NamedTemporaryFile(dir=path.parent, delete=False) as file:
        temp = Path(file.name)
        try:
            file.write(data)
            file.flush()
            os.fchmod(file.fileno(), mode)
            os.fsync(file.fileno())
            temp.replace(path)
        finally:
            temp.unlink(missing_ok=True)


def save(path: Path, state: Path, patch: dict) -> None:
    path = path.resolve()
    state.mkdir(parents=True, exist_ok=True)
    with (state / "config-write.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        original = path.read_bytes()
        config = json.loads(original)
        changes = patch["values"]
        for key, value in changes.items():
            if key in config and config[key] != value and key in patch["before"] and config[key] != patch["before"][key]:
                raise ValueError(f"{key} changed on disk. Reopen settings and retry.")

        if all(key in config and config[key] == value for key, value in changes.items()):
            return
        for key in ("wallpaper", "canvasLayouts"):
            if key in changes and config.get(key) and config[key] != changes[key]:
                recovery = state / f"previous-{key}.json"
                write_atomic(recovery, (json.dumps({key: config[key]}, indent=2) + "\n").encode(), 0o600)

        config.update(changes)
        updated = (json.dumps(config, ensure_ascii=False, indent=2) + "\n").encode()
        if path.read_bytes() != original:
            raise ValueError("Settings changed on disk during the write.")
        write_atomic(path, updated, path.stat().st_mode & 0o777)


if __name__ == "__main__":
    try:
        save(Path(sys.argv[1]), Path(sys.argv[2]), json.loads(sys.argv[3]))
    except (OSError, ValueError) as error:
        print(error, file=sys.stderr)
        sys.exit(1)
