#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'USAGE'
Usage: ./install.sh [--deps] [--update]

Install Lunara for the current user.
  --deps    Install supporting packages with pacman on Arch Linux
  --update  Fast-forward an existing checkout from its upstream
USAGE
}

install_deps=false
update=false
for option in "$@"; do
    case "$option" in
        --deps) install_deps=true ;;
        --update) update=true ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
done

if (( EUID == 0 )); then
    echo "Run this installer as your desktop user. --deps uses sudo for packages." >&2
    exit 1
fi

if "$install_deps"; then
    if ! command -v pacman >/dev/null; then
        echo "Install the dependencies for your distribution and rerun without --deps." >&2
        exit 1
    fi
    packages=(git python kbd quickshell ttf-jetbrains-mono-nerd qt6-imageformats qt6-multimedia-ffmpeg ffmpeg cava matugen cliphist wl-clipboard)
    if ! command -v hyprctl >/dev/null; then
        packages+=(hyprland)
    fi
    sudo pacman -S --needed "${packages[@]}"
fi

for dependency in git python3 hyprctl; do
    if ! command -v "$dependency" >/dev/null; then
        echo "Missing dependency: $dependency. Install it or use --deps on Arch Linux." >&2
        exit 1
    fi
done
if ! command -v quickshell >/dev/null && ! command -v qs >/dev/null; then
    echo "Missing dependency: Quickshell. Install it or use --deps on Arch Linux." >&2
    exit 1
fi

repo=https://github.com/solynxdev/lunara.git
source_dir="${XDG_DATA_HOME:-$HOME/.local/share}/lunara"
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/lunara"
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/lunara"
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/lunara"
bin_dir="$HOME/.local/bin"
script_dir=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)

if [[ -e "$source_dir" || -L "$source_dir" ]]; then
    if [[ ! -f "$source_dir/shell.qml" || ! -x "$source_dir/scripts/lunara" ]]; then
        if ! "$update" || [[ ! -d "$source_dir/.git" || ! -f "$source_dir/shell.qml" ]]; then
            printf 'An incomplete or unrelated directory already exists at %s\n' "$source_dir" >&2
            exit 1
        fi
    fi
    if "$update"; then
        git -C "$source_dir" pull --ff-only
    fi
else
    mkdir -p -- "$(dirname -- "$source_dir")"
    if [[ -f "$script_dir/shell.qml" && -e "$script_dir/.git" ]]; then
        git clone --no-local -- "$script_dir" "$source_dir"
        upstream=$(git -C "$script_dir" remote get-url origin 2>/dev/null || printf '%s' "$repo")
        git -C "$source_dir" remote set-url origin "$upstream"
    else
        git clone -- "$repo" "$source_dir"
    fi
fi

if [[ ! -x "$source_dir/scripts/lunara" ]]; then
    echo "The installed revision is missing the Lunara launcher. Update it to a revision with installer support." >&2
    exit 1
fi

mkdir -p -- "$config_dir/user-themes" "$state_dir" "$cache_dir" "$bin_dir"
if [[ ! -e "$config_dir/config.json" && ! -L "$config_dir/config.json" ]]; then
    (set -o noclobber; printf '{}\n' > "$config_dir/config.json")
fi
if [[ ! -e "$bin_dir/lunara" && ! -L "$bin_dir/lunara" ]]; then
    ln -s -- "$source_dir/scripts/lunara" "$bin_dir/lunara"
elif [[ "$(readlink -f -- "$bin_dir/lunara")" != "$source_dir/scripts/lunara" ]]; then
    printf 'Existing launcher kept at %s. Use %s to launch this checkout.\n' \
        "$bin_dir/lunara" "$source_dir/scripts/lunara"
fi

printf 'Lunara is installed at %s\n' "$source_dir"
printf 'Start it from Hyprland with %q start\n' "$source_dir/scripts/lunara"
