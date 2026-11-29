#!/usr/bin/env bash
set -euo pipefail

source_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
theme="$source_dir/assets/sddm/lunara"
destination=/usr/share/sddm/themes/lunara
override=/etc/sddm.conf.d/90-lunara-theme.conf

if (( $# > 1 )) || [[ "${1:-}" != "" && "$1" != "--preview" ]]; then
    printf 'Usage: %s [--preview]\n' "$0" >&2
    exit 2
fi

profile_home=()
if (( EUID == 0 )) && [[ -n "${SUDO_USER:-}" && "$SUDO_USER" != root ]]; then
    IFS=: read -r _ _ _ _ _ profile_path _ < <(getent passwd "$SUDO_USER")
    profile_home=("$profile_path")
fi

staged="$(mktemp -d)"
trap 'rm -rf -- "$staged"' EXIT
install -d -m 755 -- "$staged/shapes" "$staged/fonts"
install -m 644 -- "$theme"/{Main.qml,LockBackdrop.qml,LockLayout.js,metadata.desktop} "$staged/"
install -m 644 -- "$theme"/shapes/{Squircle.qml,squircle-wing.frag.qsb} "$staged/shapes/"
install -m 644 -- "$theme"/fonts/{Fredoka.ttf,Fredoka-OFL.txt,GoogleSansFlex.ttf,GoogleSansFlex-OFL.txt} "$staged/fonts/"
python3 "$source_dir/scripts/export-sddm-look.py" "$staged" "${profile_home[@]}"

if [[ "${1:-}" == "--preview" ]]; then
    sddm-greeter-qt6 --test-mode --theme "$staged"
    exit
fi

printf '[Theme]\nCurrent=lunara\n' > "$staged/sddm-theme.conf"
admin=()
if (( EUID != 0 )); then
    admin=(sudo)
fi
"${admin[@]}" install -d -m 755 -- "$destination" "$destination/shapes" "$destination/fonts" /etc/sddm.conf.d
"${admin[@]}" install -m 644 -- "$staged"/shapes/* "$destination/shapes/"
"${admin[@]}" install -m 644 -- "$staged"/fonts/* "$destination/fonts/"
if [[ -f "$staged/wallpaper" ]]; then
    "${admin[@]}" install -m 644 -- "$staged/wallpaper" "$destination/wallpaper"
fi
"${admin[@]}" install -m 644 -- "$staged"/{Main.qml,LockBackdrop.qml,LockLayout.js,metadata.desktop,theme.conf} "$destination/"
"${admin[@]}" install -m 644 -- "$staged/sddm-theme.conf" "$override"
printf 'Lunara is ready for the next SDDM greeter start.\n'
