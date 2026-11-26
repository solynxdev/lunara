#!/usr/bin/env bash
set -euo pipefail

source_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
exec qs -p "$source_dir/shell.qml" ipc call lunara launcher
