import json
import os
import sys
from pathlib import Path

HOME = Path.home()
SOURCE = Path(__file__).resolve().parents[1]
CONFIG_HOME = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
CONFIG_DIR = CONFIG_HOME / "lunara"
CACHE_DIR = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "lunara"
STATE_DIR = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "lunara"
HYPRLAND_COLORS = STATE_DIR / "hyprland.lua"


def load_themes() -> dict[str, dict]:
    themes = {}
    for directory in (SOURCE / "themes", CONFIG_DIR / "user-themes"):
        for path in sorted(directory.glob("*.json")):
            try:
                theme = json.loads(path.read_text(encoding="utf-8"))
                if not isinstance(theme, dict):
                    continue
                theme_id = theme.get("id", path.stem)
                if not isinstance(theme_id, str) or not theme_id:
                    continue
                theme["id"] = theme_id
                theme.setdefault("name", theme_id)
                themes[theme_id] = theme
            except (OSError, ValueError) as error:
                print(f"lunara: skipping {path}: {error}", file=sys.stderr)
    return themes
