#!/usr/bin/env python3
"""Copy the public lock appearance into a standalone SDDM theme directory."""

import base64
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys


def read_object(path):
    try:
        data = json.loads(path.read_text())
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def selected_layout(profile):
    try:
        data = json.loads(profile.get("canvasLayouts", "{}"))
    except (TypeError, ValueError):
        return {}
    if not isinstance(data, dict):
        return {}
    layouts = {"default": data.get("lock", {})}
    outputs = data.get("outputs", {})
    if isinstance(outputs, dict):
        for name, output in outputs.items():
            if isinstance(output, dict) and isinstance(output.get("lock"), dict):
                layouts[name] = output["lock"]
    return {
        name: {
            key: {role: value[role] for role in ("x", "y", "scale", "angle", "layer")
                  if type(value.get(role)) in (float, int)}
            for key in ("clock", "date", "avatar", "power")
            if isinstance(value := layout.get(key), dict)
        }
        for name, layout in layouts.items() if isinstance(layout, dict)
    }


def wallpaper(profile, destination, home):
    backdrop = profile.get("lockBackground", "wallpaper")
    if backdrop == "theme":
        return ""
    configured = profile.get("lockWallpaper") if backdrop == "custom" else None
    selected = configured or profile.get("wallpaper")
    if not isinstance(selected, str) or not selected:
        return ""
    source = home / selected[2:] if selected.startswith("~/") else Path(os.path.expanduser(selected))
    if not source.is_file():
        print("Lunara could not read the lock wallpaper. The greeter will use its theme backdrop.", file=sys.stderr)
        return ""
    if source.suffix.lower() in (".mp4", ".webm"):
        try:
            poster = subprocess.run(
                [sys.executable, str(Path(__file__).with_name("wallpaper-poster.py")), str(source)],
                capture_output=True, text=True, check=True, timeout=25
            )
            source = Path(poster.stdout.strip())
        except (OSError, subprocess.SubprocessError):
            print("Lunara could not read a wallpaper video frame. The greeter will use its theme backdrop.", file=sys.stderr)
            return ""
    shutil.copyfile(source, destination / "wallpaper")
    return "wallpaper"


def main():
    destination = Path(sys.argv[1])
    home = Path(sys.argv[2]) if len(sys.argv) > 2 else Path.home()
    config_dir = Path(os.environ.get("XDG_CONFIG_HOME") or home / ".config") / "lunara"
    cache_dir = Path(os.environ.get("XDG_CACHE_HOME") or home / ".cache") / "lunara"
    profile = read_object(config_dir / "config.json")
    palette = read_object(cache_dir / "palette.json")
    generated = read_object(cache_dir / "matugen.json") if profile.get("theme") == "matugen" else {}
    if palette.get("theme_id") != profile.get("theme"):
        palette = {}
    roles = generated.get("roles", {})
    if not isinstance(roles, dict):
        roles = {}

    def color(key, fallback):
        candidate = palette.get(key, fallback)
        return candidate if isinstance(candidate, str) and re.fullmatch(r"#[\da-fA-F]{6}", candidate) else fallback

    def scalar(key, default):
        candidate = profile.get(key, default)
        return candidate if type(candidate) is type(default) else default

    # Keep the config parseable by QSettings and copy only visual settings.
    name = scalar("fontFamily", "")
    font_family = f'"{name}"' if re.fullmatch(r"[\w .+()-]+", name) else ""
    alignment = scalar("lockAlign", "center")
    if alignment not in ("left", "center", "right"):
        alignment = "center"
    layout = base64.b64encode(json.dumps(selected_layout(profile), separators=(",", ":")).encode()).decode()
    configured = {
        "background": wallpaper(profile, destination, home),
        "dark": str(palette.get("dark", True) is not False).lower(),
        "base": color("base", "#1e1e2e"),
        "mantle": color("mantle", "#181825"),
        "surface": color("surface", "#1e1e2e"),
        "surfaceLow": color("m3SurfaceLow", "#181825"),
        "surfaceHigh": color("m3SurfaceHigh", "#313244"),
        "foreground": color("m3OnSurface", "#cdd6f4"),
        "secondaryText": color("m3OnSurfaceVariant", color("muted", "#a6adc8")),
        "accent": color("m3Primary", "#c4ffb0"),
        "onAccent": color("m3OnPrimary", "#11111b"),
        "errorColor": color("red", "#f38ba8"),
        "successColor": color("green", "#a6e3a1"),
        "fontFamily": font_family,
        "edge": "bottom" if profile.get("barPosition") == "bottom" else "top",
        "margin": scalar("barMargin", 8),
        "attached": str(scalar("barFloating", True)).lower(),
        "minimal": str(scalar("lockMinimal", True)).lower(),
        "showAvatar": str(scalar("lockShowAvatar", True)).lower(),
        "showPower": str(scalar("lockShowPower", True)).lower(),
        "clock24Hour": str(scalar("clock24Hour", True)).lower(),
        "seconds": str(scalar("lockShowSeconds", False)).lower(),
        "reduceMotion": str(scalar("reduceMotion", False)).lower(),
        "blur": scalar("lockBlur", 45),
        "dim": scalar("lockDim", 55),
        "alignment": alignment,
        "layout": layout,
    }
    for setting, role in (("secondaryText", "on_surface_variant"), ("errorColor", "error")):
        value = roles.get(role)
        if isinstance(value, str) and re.fullmatch(r"#[\da-fA-F]{6}", value):
            configured[setting] = value
    (destination / "theme.conf").write_text("[General]\n" + "".join(f"{key}={value}\n" for key, value in configured.items()))


if __name__ == "__main__":
    main()
