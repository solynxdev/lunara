#!/usr/bin/env python3
"""Normalize `matugen image ... --json hex --dry-run` output to a Lunara theme.

Matugen speaks Material You; Lunara speaks Catppuccin-shaped tokens. Keeping
the translation in one script means Theme.qml has exactly one resolver for
built-in themes, custom themes, and matugen.
"""
import json
import sys

# Material key -> canonical Catppuccin-ish key. First match wins.
MAP = {
    "crust": ["surface_container_lowest", "surface_dim"],
    "mantle": ["surface_container_low", "surface_dim"],
    "base": ["surface_container", "surface"],
    "surface0": ["surface_container_high", "surface_container"],
    "surface1": ["surface_container_highest", "surface_bright"],
    "surface2": ["surface_bright", "surface_container_highest"],
    "text": ["on_surface"],
    "subtext1": ["on_surface_variant", "on_surface"],
    "subtext0": ["on_surface_variant", "on_surface"],
    "overlay0": ["outline_variant", "outline"],
    "overlay1": ["outline", "outline_variant"],
    "green": ["primary"],
    "red": ["error"],
    "yellow": ["tertiary"],
    "blue": ["secondary"],
    "mauve": ["tertiary"],
    "teal": ["secondary"],
    "peach": ["tertiary"],
    "pink": ["error"],
}

# Material 3 role names that pass through unchanged. The Catppuccin-shaped
# `colors` map stays for existing components; `roles` is the Material layer
# that new surfaces read, so containers and tonal steps are the real generated
# values instead of approximations mixed in QML.
ROLES = [
    "primary", "on_primary", "primary_container", "on_primary_container",
    "secondary", "on_secondary", "secondary_container", "on_secondary_container",
    "tertiary", "on_tertiary", "tertiary_container", "on_tertiary_container",
    "error", "on_error", "error_container", "on_error_container",
    "background", "on_background",
    "surface", "on_surface", "surface_variant", "on_surface_variant",
    "surface_dim", "surface_bright",
    "surface_container_lowest", "surface_container_low",
    "surface_container", "surface_container_high", "surface_container_highest",
    "outline", "outline_variant",
    "inverse_surface", "inverse_on_surface", "inverse_primary",
    "scrim", "shadow",
]

FALLBACKS = {
    "crust": "#11111b",
    "mantle": "#181825",
    "base": "#1e1e2e",
    "surface0": "#313244",
    "surface1": "#45475a",
    "surface2": "#585b70",
    "text": "#cdd6f4",
    "subtext1": "#bac2de",
    "subtext0": "#a6adc8",
    "overlay0": "#6c7086",
    "overlay1": "#7f849c",
    "green": "#a6e3a1",
    "red": "#f38ba8",
    "yellow": "#f9e2af",
    "blue": "#89b4fa",
    "mauve": "#cba6f7",
    "teal": "#94e2d5",
    "peach": "#fab387",
    "pink": "#f5c2e7",
}


def unwrap(value):
    """matugen can emit {hex: ...}, {default: {hex: ...}} or plain strings."""
    if isinstance(value, str):
        return value
    if isinstance(value, dict):
        for key in ("hex", "color", "default", "dark", "light"):
            if key in value:
                got = unwrap(value[key])
                if got:
                    return got
    return None


def rgb(hex_color: str | None) -> tuple[int, int, int] | None:
    if not hex_color or len(hex_color) != 7 or not hex_color.startswith("#"):
        return None
    try:
        return tuple(int(hex_color[index:index + 2], 16) for index in (1, 3, 5))
    except ValueError:
        return None


def grayscale(color: str) -> str:
    channels = rgb(color)
    if channels is None:
        return color
    level = round(sum(channel * weight for channel, weight in zip(channels, (0.2126, 0.7152, 0.0722))))
    return "#" + f"{level:02x}" * 3


def main():
    try:
        raw = json.load(sys.stdin)
    except Exception:
        sys.exit(1)

    # v4 dumps {"colors": {"primary": {...}, ...}}; older versions were flatter.
    colors = raw.get("colors", raw)
    out = {}
    for canonical, keys in MAP.items():
        value = None
        for key in keys:
            value = unwrap(colors.get(key))
            if value:
                break
        out[canonical] = value or FALLBACKS[canonical]

    mode = sys.argv[1] if len(sys.argv) > 1 else "dark"
    roles = {}
    for name in ROLES:
        value = unwrap(colors.get(name))
        if value:
            roles[name] = value
    source = rgb(unwrap(colors.get("source_color")))
    if source is not None and max(source) - min(source) <= 12:
        out = {key: value if key in ("red", "pink") else grayscale(value) for key, value in out.items()}
        roles = {key: value if "error" in key else grayscale(value) for key, value in roles.items()}

    theme = {
        "id": "matugen",
        "name": "Matugen",
        "dark": mode != "light",
        "matugen": True,
        "accent": out["green"],
        "accentText": roles.get("on_primary") or out["crust"],
        "colors": out,
        "roles": roles,
    }
    json.dump(theme, sys.stdout, ensure_ascii=False)
    print()


if __name__ == "__main__":
    main()
