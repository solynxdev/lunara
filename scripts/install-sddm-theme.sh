#!/usr/bin/env bash
set -euo pipefail

source_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
theme="$source_dir/assets/sddm/lunara"
destination=/usr/share/sddm/themes/lunara
override=/etc/sddm.conf.d/90-lunara-theme.conf

if (( EUID != 0 )); then
    exec sudo -- "$0" "$@"
fi

install -d -m 755 -- "$destination" /etc/sddm.conf.d
install -m 644 -- "$theme"/{Main.qml,LunaraMark.qml,metadata.desktop,theme.conf} "$destination/"
printf '[Theme]\nCurrent=lunara\n' | install -m 644 /dev/stdin "$override"
printf 'Lunara is ready for the next SDDM greeter start.\n'
