#!/usr/bin/env python3
"""Export Lunara's resolved palette to the rest of the desktop.

The shell calls this with --palette-json after it resolves a theme, so app
surfaces always match what Lunara is actually drawing. It can also resolve the
palette itself with --resolve for a first run, a repair, or a login hook.

The integration templates live alongside the shell source and use {{token}}
placeholders. Only generated files are written; hand-authored configs are left
alone.
"""

from __future__ import annotations

import argparse
import colorsys
import configparser
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

from lunara_paths import CACHE_DIR, CONFIG_DIR, CONFIG_HOME, HOME, HYPRLAND_COLORS, SOURCE, STATE_DIR, load_themes

CONFIG = CONFIG_DIR / "config.json"
CACHE = CACHE_DIR / "matugen.json"
PALETTE_OUT = CACHE_DIR / "palette.json"
TEMPLATES = SOURCE / "integrations" / "templates"
BACKUPS = STATE_DIR / "backups"
OBSIDIAN_OUT = CONFIG_HOME / "obsidian" / "themes" / "Lunara"

# Per-app switches and options. Every target family has an `enabled` flag so
# the Integrations page can hand a single app back to its own config. Yazi also
# exposes a small theme schema; the rest keep the shared palette rules.
DEFAULT_APPS = {
    "kitty": {"enabled": True, "opacity": 0.85, "blur": True},
    "ghostty": {"enabled": True},
    "btop": {"enabled": True},
    "cava": {"enabled": True},
    "fastfetch": {"enabled": True},
    "yazi": {
        "enabled": True,
        "background": "terminal",
        "foreground": "text",
        "accent": "accent",
        "border": "line",
        "selection": "accent",
        "borderSymbol": "│",
    },
    "nvim": {"enabled": True},
    "micro": {"enabled": True},
    "fish": {"enabled": True},
    "gtk": {"enabled": True},
    "nautilus": {"enabled": True},
    "zed": {"enabled": True, "opacity": 0.88},
    "obsidian": {"enabled": True},
    "firefox": {"enabled": True},
    "zen": {"enabled": True},
    "vesktop": {"enabled": True},
    "spicetify": {"enabled": True},
    "hyprland": {"enabled": True},
}

DEFAULT_OPTIONS = {
    "enabled": True,
    "opacity": 0.85,
    "opacityGui": 0.88,
    "reload": True,
    "applySpicetify": False,
    "backup": True,
    "apps": DEFAULT_APPS,
}

# Catppuccin ANSI ramps. Terminal syntax colours stay semantic instead of
# following the wallpaper accent, matching Memory/config/04 Palette.
ANSI_DARK = [
    "#45475a", "#f38ba8", "#a6e3a1", "#f9e2af",
    "#89b4fa", "#f5c2e7", "#94e2d5", "#bac2de",
    "#585b70", "#f38ba8", "#a6e3a1", "#f9e2af",
    "#89b4fa", "#f5c2e7", "#94e2d5", "#a6adc8",
]
ANSI_LIGHT = [
    "#5c5f77", "#d20f39", "#40a02b", "#df8e1d",
    "#1e66f5", "#ea76cb", "#179299", "#acb0be",
    "#6c6f85", "#d20f39", "#40a02b", "#df8e1d",
    "#1e66f5", "#ea76cb", "#179299", "#bcc0cc",
]

# (template, output path, reload family). A family can have several outputs.
TARGETS = [
    ("kitty-colors.conf", "kitty/lunara-colors.conf", "kitty"),
    ("ghostty-colors", "ghostty/lunara-colors", "ghostty"),
    ("btop.theme", "btop/themes/lunara.theme", "btop"),
    ("cava.theme", "cava/themes/lunara", "cava"),
    ("fastfetch.jsonc", "fastfetch/config.jsonc", "fastfetch"),
    ("yazi-theme.toml", "yazi/theme.toml", "yazi"),
    ("nvim-colors.lua", "nvim/colors/lunara.lua", "nvim"),
    ("micro.micro", "micro/colorschemes/lunara.micro", "micro"),
    ("fish-colors.fish", "fish/conf.d/99-lunara.fish", "fish"),
    ("gtk.css", "gtk-3.0/gtk.css", "gtk"),
    ("gtk.css", "gtk-4.0/gtk.css", "gtk"),
    ("zed-theme.json", "zed/themes/lunara.json", "zed"),
    ("obsidian.css", "obsidian/themes/Lunara/theme.css", "obsidian"),
    ("firefox-palette.css", "firefox/chrome/palette.css", "firefox"),
    ("vesktop-quickcss.css", "vesktop/settings/quickCss.css", "vesktop"),
    ("spicetify-color.ini", "spicetify/Themes/Lunara/color.ini", "spicetify"),
    ("spicetify-user.css", "spicetify/Themes/Lunara/user.css", "spicetify"),
    ("hyprland.lua", HYPRLAND_COLORS, "hyprland"),
]

FALLBACK = {
    "id": "catppuccin-mocha-mint",
    "name": "Catppuccin Mocha Mint",
    "dark": True,
    "accent": "#c4ffb0",
    "accentText": "#11111b",
    "colors": {
        "base": "#1e1e2e", "mantle": "#181825", "crust": "#11111b",
        "text": "#cdd6f4", "subtext0": "#a6adc8", "subtext1": "#bac2de",
        "surface0": "#313244", "surface1": "#45475a", "surface2": "#585b70",
        "overlay0": "#6c7086", "overlay1": "#7f849c", "overlay2": "#9399b2",
        "green": "#a6e3a1", "red": "#f38ba8", "yellow": "#f9e2af",
        "blue": "#89b4fa", "mauve": "#cba6f7", "teal": "#94e2d5",
        "peach": "#fab387", "pink": "#f5c2e7",
    },
}


def die(message: str) -> "NoReturn":
    print(f"lunara app theme: {message}", file=sys.stderr)
    raise SystemExit(2)


def read_json(path: Path):
    try:
        with path.open("r", encoding="utf-8") as handle:
            return json.load(handle)
    except Exception:
        return None


def norm_hex(value: str, fallback: str = "#000000") -> str:
    if not isinstance(value, str):
        return fallback
    match = re.fullmatch(r"#?([0-9a-fA-F]{6}|[0-9a-fA-F]{8})", value.strip())
    if not match:
        return fallback
    raw = match.group(1).lower()
    if len(raw) == 8:
        # QML often stringifies with an opaque alpha channel.
        raw = raw[2:] if raw[:2] == "ff" else raw[:6]
    return "#" + raw


def rgb(value: str) -> tuple[int, int, int]:
    value = norm_hex(value)[1:]
    return int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16)


def hex_raw(value: str) -> str:
    return norm_hex(value)[1:]


def alpha_hex(alpha: float) -> str:
    return f"{max(0, min(255, round(alpha * 255))):02x}"


def rgba(value: str, alpha: float) -> str:
    r, g, b = rgb(value)
    return f"rgba({r}, {g}, {b}, {alpha:.2f})"


def hex8(value: str, alpha: float) -> str:
    return norm_hex(value) + alpha_hex(alpha)


def luminance(value: str) -> float:
    def channel(v: float) -> float:
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4

    r, g, b = (c / 255 for c in rgb(value))
    return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)


def contrast(a: str, b: str) -> float:
    la, lb = luminance(a), luminance(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def mix(a: str, b: str, amount: float) -> str:
    ar, ag, ab = rgb(a)
    br, bg, bb = rgb(b)
    return "#" + "".join(
        f"{round(x * (1 - amount) + y * amount):02x}"
        for x, y in ((ar, br), (ag, bg), (ab, bb))
    )


def readable_foreground(value: str, background: str, minimum: float = 4.5) -> str:
    """Lift a colour toward white/black until it is readable on the surface."""
    if contrast(value, background) >= minimum:
        return value
    target = "#ffffff" if luminance(background) < 0.5 else "#000000"
    out = value
    for step in range(1, 21):
        out = mix(value, target, step / 20)
        if contrast(out, background) >= minimum:
            return out
    return target


def browser_profile(*directories: Path) -> Path | None:
    for directory in directories:
        profiles = configparser.ConfigParser(interpolation=None)
        try:
            profiles.read(directory / "profiles.ini", encoding="utf-8")
        except (OSError, ValueError, configparser.Error):
            continue

        installs = []
        defaults = []
        others = []
        for section in profiles.sections():
            entry = profiles[section]
            if section.startswith("Install") and entry.get("Default"):
                installs.append(directory / entry["Default"])
            if section.startswith("Profile") and entry.get("Path"):
                profile = Path(entry["Path"]).expanduser()
                if entry.get("IsRelative", "1") == "1":
                    profile = directory / profile
                candidates = defaults if entry.get("Default") == "1" else others
                candidates.append(profile)
        for profile in installs + defaults + others:
            if profile.is_absolute() and profile.is_dir():
                return profile
    return None


def browser_targets():
    firefox = browser_profile(CONFIG_HOME / "mozilla" / "firefox", HOME / ".mozilla" / "firefox")
    if firefox is not None:
        yield "firefox-palette.css", firefox / "chrome" / "palette.css", "firefox"

    zen = browser_profile(CONFIG_HOME / "zen", HOME / ".zen")
    if zen is not None:
        chrome = zen / "chrome"
        yield "firefox-palette.css", chrome / "palette.css", "zen"
        yield "zen-userChrome.css", chrome / "userChrome.css", "zen"
        yield "zen-userContent.css", chrome / "userContent.css", "zen"


def resolve_palette(config: dict) -> dict:
    theme_id = str(config.get("theme") or "catppuccin-mocha-mint")
    themes = load_themes()
    theme = read_json(CACHE) if theme_id == "matugen" else themes.get(theme_id)
    if not isinstance(theme, dict):
        theme = themes.get("catppuccin-mocha-mint", FALLBACK)

    colors = theme.get("colors") or {}
    fallback = FALLBACK["colors"]

    def pick(key: str, *alts: str) -> str:
        for candidate in (key,) + alts:
            if isinstance(colors.get(candidate), str):
                return norm_hex(colors[candidate], norm_hex(fallback[candidate]))
        return norm_hex(fallback[key])

    accent_override = str(config.get("accentOverride") or "").strip()
    accent = norm_hex(accent_override) if accent_override else norm_hex(
        theme.get("accent") or colors.get("green") or fallback["green"]
    )
    dark = theme.get("dark") is not False
    surface = pick("base")

    text = readable_foreground(pick("text"), surface, 7.0)
    muted = readable_foreground(pick("subtext1", "subtext0"), surface, 4.5)
    faint = readable_foreground(pick("overlay1", "overlay0"), surface, 3.0)
    accent = readable_foreground(accent, surface, 3.0)

    roles = theme.get("roles") or {}
    material = {
        prop: roles[key]
        for prop, key in {
            "m3Background": "surface",
            "m3SurfaceLow": "surface_container_low",
            "m3Surface": "surface_container",
            "m3SurfaceHigh": "surface_container_high",
            "m3OnSurface": "on_surface",
            "m3OutlineVariant": "outline_variant",
            "m3Primary": "primary",
            "m3OnPrimary": "on_primary",
        }.items()
        if isinstance(roles.get(key), str)
    }
    if accent_override:
        material["m3Primary"] = accent
        material["m3OnPrimary"] = readable_foreground("#ffffff", accent)

    return {
        **material,
        "theme_id": theme.get("id") or theme_id,
        "theme_name": theme.get("name") or theme_id,
        "dark": dark,
        "base": pick("crust"),
        "mantle": pick("mantle"),
        "surface": surface,
        "surface2": pick("surface0", "surface1"),
        "text": text,
        "muted": muted,
        "faint": faint,
        "line": pick("surface0", "surface1"),
        "accent": accent,
        "accentText": norm_hex(theme.get("accentText") or colors.get("crust") or "#11111b"),
        "red": pick("red"),
        "green": pick("green"),
        "yellow": pick("yellow"),
        "blue": pick("blue"),
        "mauve": pick("mauve"),
        "teal": pick("teal"),
        "peach": pick("peach"),
        "pink": pick("pink"),
    }


def normalize_palette(data: dict) -> dict:
    """Accept either the shell payload or a resolved palette file."""
    palette = dict(data)
    palette["dark"] = palette.get("dark") is not False
    for key in ("base", "mantle", "surface", "surface2", "text", "muted",
                "faint", "line", "accent", "accentText", "red", "green",
                "yellow", "blue", "mauve", "teal", "peach", "pink"):
        palette[key] = norm_hex(str(palette.get(key, FALLBACK["colors"].get(key, "#000000"))))
    palette.setdefault("theme_id", "lunara")
    palette.setdefault("theme_name", "Lunara")
    palette["text"] = readable_foreground(palette["text"], palette["surface"], 7.0)
    palette["muted"] = readable_foreground(palette["muted"], palette["surface"], 4.5)
    palette["faint"] = readable_foreground(palette["faint"], palette["surface"], 3.0)
    palette["accent"] = readable_foreground(palette["accent"], palette["surface"], 3.0)
    return palette


def options(config: dict) -> dict:
    # Deep-copy so a user config can never mutate the module defaults.
    opts = json.loads(json.dumps(DEFAULT_OPTIONS))
    loaded = config.get("appTheme", {"enabled": False})
    if isinstance(loaded, dict):
        loaded = dict(loaded)
        apps = loaded.pop("apps", None)
        opts.update(loaded)
        if isinstance(apps, dict):
            for family, values in apps.items():
                if not isinstance(values, dict):
                    continue
                merged = dict(opts["apps"].get(family, {}))
                merged.update(values)
                opts["apps"][family] = merged
    opts["opacity"] = max(0.0, min(1.0, float(opts.get("opacity", 0.85))))
    opts["opacityGui"] = max(0.0, min(1.0, float(opts.get("opacityGui", 0.88))))
    for family in ("kitty", "zed"):
        app = opts["apps"].setdefault(family, {})
        fallback = opts["opacity"] if family == "kitty" else opts["opacityGui"]
        app["opacity"] = max(0.0, min(1.0, float(app.get("opacity", fallback))))
    return opts


def app_enabled(opts: dict, family: str) -> bool:
    return bool(opts.get("apps", {}).get(family, {}).get("enabled", True))


def token_color(value, palette: dict, fallback: str) -> str:
    """A palette token name, a literal hex colour, or a fallback token."""
    text = str(value or "").strip()
    if re.fullmatch(r"#?[0-9a-fA-F]{6}([0-9a-fA-F]{2})?", text):
        return norm_hex(text)
    if text in palette:
        return palette[text]
    return palette.get(fallback, palette.get("surface", "#000000"))


def toml_string(value: str) -> str:
    return str(value).replace("\\", "\\\\").replace('"', '\\"')


def placeholders(palette: dict, opts: dict, config: dict) -> dict:
    out: dict[str, str] = {
        "nautilus_window": token_color("m3Surface", palette, "mantle"),
        "nautilus_view": token_color("m3Background", palette, "surface"),
        "nautilus_sidebar": token_color("m3SurfaceLow", palette, "mantle"),
        "nautilus_raised": token_color("m3SurfaceHigh", palette, "surface2"),
        "nautilus_text": token_color("m3OnSurface", palette, "text"),
        "nautilus_line": token_color("m3OutlineVariant", palette, "line"),
        "nautilus_accent": token_color("m3Primary", palette, "accent"),
        "nautilus_on_accent": token_color("m3OnPrimary", palette, "accentText"),
    }
    palette = {**palette, "surface": palette["mantle"]}
    tokens = [
        "base", "mantle", "surface", "surface2", "text", "muted", "faint",
        "line", "accent", "accentText", "red", "green", "yellow", "blue",
        "mauve", "teal", "peach", "pink",
    ]
    alphas = (0.14, 0.22, 0.33, 0.66, 0.85, 0.88, 0.92,
              opts["opacity"], opts["opacityGui"])
    for token in tokens:
        value = palette[token]
        out[token] = value
        out[f"{token}_raw"] = hex_raw(value)
        out[f"{token}_rgb"] = ", ".join(str(c) for c in rgb(value))
        out[f"{token}_rgba"] = rgba(value, opts["opacity"])
        out[f"{token}_rgba_gui"] = rgba(value, opts["opacityGui"])
        for alpha in alphas:
            tag = f"{round(alpha * 100):02d}"
            out[f"{token}_a{tag}"] = hex8(value, alpha)
            out[f"{token}_rgba{tag}"] = rgba(value, alpha)

    # Solid hover/active derivatives for formats that reject alpha (Neovim,
    # Spicetify color.ini) and for accent ramps in CSS app themes.
    for token in ("accent", "red", "green", "yellow", "blue", "teal", "peach"):
        base_value = palette[token]
        out[f"{token}_hover"] = mix(base_value, "#ffffff", 0.14)
        out[f"{token}_active"] = mix(base_value, "#000000", 0.14)
        out[f"{token}_hover_raw"] = hex_raw(out[f"{token}_hover"])
        out[f"{token}_active_raw"] = hex_raw(out[f"{token}_active"])

    # Subtle semantic backdrops (a token tinted into base) for chrome that
    # cannot use alpha, e.g. Firefox's success/warning/critical panels.
    for token in ("red", "green", "yellow", "blue"):
        out[f"{token}_tint"] = mix(palette[token], palette["base"], 0.86)

    radius = int(config.get("radius") or 0)
    radius_large = 0 if radius == 0 else max(10, radius + 4)
    out.update({
        "opacity": f"{opts['opacity']:.2f}",
        "opacity_gui": f"{opts['opacityGui']:.2f}",
        "opacity_pct": str(round(opts["opacity"] * 100)),
        "opacity_gui_pct": str(round(opts["opacityGui"] * 100)),
        "radius": str(radius),
        "radius_large": str(radius_large),
        "font": str(config.get("fontFamily") or "JetBrainsMono Nerd Font"),
        "theme_id": palette.get("theme_id", "lunara"),
        "theme_name": palette.get("theme_name", "Lunara"),
        "light": "true" if palette.get("dark") is False else "false",
        "appearance": "light" if palette.get("dark") is False else "dark",
    })

    # --- per-app options --------------------------------------------------
    kitty = opts["apps"].get("kitty", {})
    out["kitty_opacity"] = f"{kitty['opacity']:.2f}"
    out["kitty_blur"] = "1" if kitty.get("blur", True) else "0"
    out["kitty_background_glass"] = rgba(palette["surface"], kitty["opacity"])

    zed_opacity = float(opts["apps"].get("zed", {}).get("opacity", opts["opacityGui"]))
    out["zed_surface"] = hex8(palette["surface"], zed_opacity)

    # Yazi's theme editor. Role values are palette token names (or literal
    # hex), so the UI can offer swatches instead of free-form colour strings.
    yazi = opts["apps"].get("yazi", {})
    background = str(yazi.get("background", "terminal")).strip()
    terminal = background == "terminal"
    yazi_bg = "reset" if terminal else token_color(background, palette, "surface")
    yazi_alt_bg = "reset" if terminal else palette["surface2"]
    yazi_fg = token_color(yazi.get("foreground"), palette, "text")
    yazi_accent = token_color(yazi.get("accent"), palette, "accent")
    yazi_border = token_color(yazi.get("border"), palette, "line")
    yazi_selection = token_color(yazi.get("selection"), palette, "accent")
    out.update({
        "yazi_terminal": "true" if terminal else "false",
        "yazi_solid": "false" if terminal else "true",
        "yazi_bg": yazi_bg,
        "yazi_alt_bg": yazi_alt_bg,
        "yazi_fg": yazi_fg,
        "yazi_muted": readable_foreground(palette["muted"], yazi_bg if not terminal else palette["surface"], 4.5),
        "yazi_faint": readable_foreground(palette["faint"], yazi_bg if not terminal else palette["surface"], 3.0),
        "yazi_accent": yazi_accent,
        "yazi_sel_text": readable_foreground(palette["accentText"], yazi_selection, 4.5),
        "yazi_border": yazi_border,
        "yazi_selection": yazi_selection,
        "yazi_red": palette["red"],
        "yazi_green": palette["green"],
        "yazi_yellow": palette["yellow"],
        "yazi_blue": palette["blue"],
        "yazi_teal": palette["teal"],
        "yazi_symbol": toml_string(str(yazi.get("borderSymbol") or "│")),
    })
    ansi = ANSI_LIGHT if palette.get("dark") is False else ANSI_DARK
    for i, value in enumerate(ansi):
        out[f"ansi{i}"] = value
        out[f"ansi{i}_raw"] = hex_raw(value)
    for name, i in {"green": 2, "yellow": 3, "blue": 4,
                    "magenta": 5, "cyan": 6}.items():
        out[f"syntax_{name}"] = readable_foreground(ansi[i], palette["surface"])
    return out


IF_BLOCK = re.compile(r"\{\{#if ([a-zA-Z0-9_]+)\}\}(.*?)\{\{/if\}\}", re.S)


def render(template: str, values: dict) -> str:
    # Tiny conditional blocks keep one template working for both terminal and
    # solid backgrounds ({{#if yazi_solid}}...{{/if}}).
    while True:
        match = IF_BLOCK.search(template)
        if not match:
            break
        key, body = match.group(1), match.group(2)
        keep = str(values.get(key, "")).strip().lower() in ("1", "true", "yes", "on")
        template = template[:match.start()] + (body if keep else "") + template[match.end():]

    missing = sorted(set(re.findall(r"\{\{([a-zA-Z0-9_]+)\}\}", template)) - set(values))
    if missing:
        die(f"template placeholders missing values: {', '.join(missing)}")
    for key, value in values.items():
        template = template.replace("{{" + key + "}}", str(value))
    return template


def atomic_write(path: Path, text: str) -> bool:
    if path.exists():
        try:
            if path.read_text(encoding="utf-8") == text:
                return False
        except Exception:
            pass
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(
        mode="w", encoding="utf-8", dir=path.parent, prefix=f".{path.name}.", delete=False
    ) as handle:
        tmp = Path(handle.name)
        handle.write(text)
    try:
        tmp.chmod(path.stat().st_mode & 0o777 if path.exists() else 0o644)
        tmp.replace(path)
    finally:
        tmp.unlink(missing_ok=True)
    return True


def backup(path: Path, root: Path) -> None:
    if not path.exists():
        return
    target = root / path.relative_to(HOME) if path.is_relative_to(HOME) else root / path.name
    if target.exists():
        return
    target.parent.mkdir(parents=True, exist_ok=True)
    if path.is_dir():
        shutil.copytree(path, target)
    else:
        shutil.copy2(path, target)


def run(cmd: list[str], timeout: int = 20) -> None:
    result = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, check=False)
    if result.returncode and not (cmd[0] == "pkill" and result.returncode == 1):
        lines = (result.stderr.strip() or result.stdout.strip()).splitlines()
        raise RuntimeError(lines[-1] if lines else f"{cmd[0]} exited with status {result.returncode}")


def reload_family(family: str, changed: set[str], opts: dict) -> None:
    if not opts.get("reload", True):
        return
    if family == "kitty" and "kitty" in changed:
        # kitty re-reads its config, including `include lunara-colors.conf`,
        # on SIGUSR1 in every running instance.
        run(["pkill", "-USR1", "-x", "kitty"])
    elif family == "nvim" and "nvim" in changed:
        run(["pkill", "-USR1", "-x", "nvim"])
    elif family == "hyprland" and "hyprland" in changed:
        run(["hyprctl", "reload"])
    elif family == "spicetify" and opts.get("applySpicetify"):
        run(["spicetify", "refresh", "-s"], timeout=40)


def ensure_obsidian_symlink(opts: dict) -> None:
    vault = opts["apps"].get("obsidian", {}).get("vault")
    if not isinstance(vault, str) or not vault:
        return
    settings = Path(vault).expanduser() / ".obsidian"
    if not settings.is_absolute() or not settings.is_dir():
        return
    theme = settings / "themes" / "Lunara"
    theme.mkdir(parents=True, exist_ok=True)
    for name in ("theme.css", "manifest.json"):
        source = OBSIDIAN_OUT / name
        link = theme / name
        if not source.exists() or link.exists() or link.is_symlink():
            continue
        try:
            link.symlink_to(source)
        except OSError as exc:
            print(f"lunara app theme: could not link Obsidian {name}: {exc}", file=sys.stderr)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--palette-json", help="resolved palette JSON from Theme.qml")
    parser.add_argument("--palette-file", help="read a resolved palette JSON file")
    parser.add_argument("--resolve", action="store_true", help="resolve from config/themes")
    parser.add_argument("--only", help="comma-separated target families")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--no-reload", action="store_true")
    args = parser.parse_args()

    config = read_json(CONFIG) or {}
    opts = options(config)
    only = {item.strip() for item in args.only.split(",")} if args.only else None
    if (not config.get("integrateHyprland", False)
            and (only is None or "hyprland" in only)
            and not args.dry_run):
        override = HYPRLAND_COLORS
        if override.is_file() and override.read_text(encoding="utf-8").startswith("-- Generated by Lunara."):
            override.unlink()
            if not args.no_reload:
                run(["hyprctl", "reload"])
    if not opts.get("enabled", True):
        return 0
    if args.palette_json:
        try:
            palette = normalize_palette(json.loads(args.palette_json))
        except Exception as exc:
            die(f"invalid --palette-json: {exc}")
    elif args.palette_file:
        loaded = read_json(Path(args.palette_file).expanduser())
        if not isinstance(loaded, dict):
            die(f"cannot read palette file: {args.palette_file}")
        palette = normalize_palette(loaded)
    else:
        palette = normalize_palette(resolve_palette(config))

    values = placeholders(palette, opts, config)
    stamp = time.strftime("%Y%m%d-%H%M%S")
    backup_root = BACKUPS / f"app-theme-{stamp}" if opts.get("backup", True) else None
    changed_families: set[str] = set()
    written: list[str] = []
    skipped: list[str] = []

    if not args.dry_run:
        atomic_write(PALETTE_OUT, json.dumps(palette, indent=2, sort_keys=True) + "\n")

    for template_name, relative_path, family in (*TARGETS, *browser_targets()):
        gtk4 = family == "gtk" and relative_path == "gtk-4.0/gtk.css"
        if only and family not in only and not (gtk4 and "nautilus" in only):
            continue
        if not app_enabled(opts, family) and not (gtk4 and app_enabled(opts, "nautilus")):
            continue
        if family == "hyprland" and not config.get("integrateHyprland", False):
            continue
        template_path = TEMPLATES / template_name
        if not template_path.exists():
            die(f"missing template: {template_path}")
        text = render(template_path.read_text(encoding="utf-8"), values) if app_enabled(opts, family) else ""
        if gtk4 and app_enabled(opts, "nautilus"):
            text += render((TEMPLATES / "nautilus.css").read_text(encoding="utf-8"), values)
        path = CONFIG_HOME / relative_path
        if args.dry_run:
            written.append(str(path))
            continue

        current = None
        if path.exists():
            try:
                current = path.read_text(encoding="utf-8")
            except Exception:
                current = None
        if current == text:
            skipped.append(str(path))
            continue

        # Back up only files that are actually about to change.
        if backup_root is not None:
            backup_root.mkdir(parents=True, exist_ok=True)
            backup(path, backup_root)
        atomic_write(path, text)
        written.append(str(path))
        changed_families.add(family)

    if not args.dry_run and (only is None or "obsidian" in only) and app_enabled(opts, "obsidian"):
        ensure_obsidian_symlink(opts)

    reload_failures = []
    if not args.dry_run and not args.no_reload:
        if (only is None or "spicetify" in only) and app_enabled(opts, "spicetify") and opts.get("applySpicetify"):
            changed_families.add("spicetify")
        for family in sorted(changed_families):
            try:
                reload_family(family, changed_families, opts)
            except (OSError, subprocess.SubprocessError, RuntimeError) as error:
                reload_failures.append(f"{family}: {error}")

    mode = "would update" if args.dry_run else "updated"
    print(f"lunara app theme: {mode} {len(written)} file(s)")
    for path in written:
        print(f"  + {path}")
    if skipped:
        print(f"lunara app theme: {len(skipped)} file(s) already current")
    print(f"lunara app theme: palette {palette['theme_name']} "
          f"({palette['theme_id']}) accent {palette['accent']}")
    for error in reload_failures:
        print(error, file=sys.stderr)
    return 1 if reload_failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
