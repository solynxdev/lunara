# Lunara

Lunara is a Material 3 shell for Hyprland, built with Quickshell. It includes an island bar, a dashboard, a launcher, a lock screen, and per-monitor widget layouts.

## Run Lunara

With Hyprland and Quickshell installed, clone and launch Lunara:

```sh
source_dir="${XDG_DATA_HOME:-$HOME/.local/share}/lunara"
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/lunara"
git clone https://github.com/solynxdev/lunara.git "$source_dir"
mkdir -p "$config_dir/user-themes"
test -e "$config_dir/config.json" || printf '{}\n' > "$config_dir/config.json"
quickshell -p "$source_dir/shell.qml"
```

| Files | Default location |
| --- | --- |
| Shell source and bundled themes | `~/.local/share/lunara/` |
| Settings | `~/.config/lunara/config.json` |
| Custom themes | `~/.config/lunara/user-themes/*.json` |
| Calendar events, integration output and backups | `~/.local/state/lunara/` |
| Generated palettes and wallpaper posters | `~/.cache/lunara/` |

Lunara respects the corresponding XDG base directories. Custom themes use the same JSON format as bundled themes. A custom theme with the same ID takes precedence. Reload Lunara after adding or editing a theme.

Use `quickshell -p "$source_dir/shell.qml" ipc call lunara launcher` to open the launcher from a keybind.

Lunara looks for wallpapers in `~/Pictures/Wallpapers` by default. Qt Multimedia enables video wallpapers, and Cava supplies audio data for the visualizer.

The **Integrations** page controls optional palette exports to desktop apps. Integration options live under `appTheme` in `config.json`. To link the Lunara theme into an Obsidian vault, set `appTheme.apps.obsidian.vault` to the vault's path.

The bundled Serpantinum components include [source attribution and the upstream AGPL license](vendor/serpantinum/README.md).
