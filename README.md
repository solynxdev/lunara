# Lunara

Lunara is a Material 3 shell for Hyprland, built with Quickshell. It includes an island bar, a dashboard, a launcher, a lock screen, and per-monitor widget layouts.

## Install Lunara

From a terminal in your Hyprland session, run:

```sh
git clone https://github.com/solynxdev/lunara.git
cd lunara
./install.sh
~/.local/bin/lunara start
```

The installer expects Hyprland, Quickshell, Python 3, and JetBrainsMono Nerd Font. The lock screen uses the system's `vlock` PAM service. On Arch Linux, run `./install.sh --deps` to install the supporting packages including Qt Multimedia, FFmpeg, Cava, and Matugen. Use `./install.sh --update` to fast-forward an existing install, then run `lunara restart` to load it.

For Hyprland autostart, launch `~/.local/bin/lunara start` from your compositor config. Use `lunara launcher`, `lunara settings`, and `lunara lock` for keybinds. The installer preserves your Lunara settings and leaves your compositor config under your control.

| Files | Default location |
| --- | --- |
| Shell source and bundled themes | `~/.local/share/lunara/` |
| Settings | `~/.config/lunara/config.json` |
| Custom themes | `~/.config/lunara/user-themes/*.json` |
| Calendar events, integration output and backups | `~/.local/state/lunara/` |
| Generated palettes and wallpaper posters | `~/.cache/lunara/` |

Lunara respects the corresponding XDG base directories. Custom themes use the same JSON format as bundled themes. A custom theme with the same ID takes precedence. Reload Lunara after adding or editing a theme.

Lunara looks for wallpapers in `~/Pictures/Wallpapers` by default. Qt Multimedia enables video wallpapers, and Cava supplies audio data for the visualizer.

The **Integrations** page controls optional palette exports to desktop apps. Integration options live under `appTheme` in `config.json`. To link the Lunara theme into an Obsidian vault, set `appTheme.apps.obsidian.vault` to the vault's path.

The bundled Serpantinum components include [source attribution and the upstream AGPL license](vendor/serpantinum/README.md).

### Keybind editor

Settings → Keybinds lists the active Hyprland bindings and shows literal definitions
where Lunara can find their source. Apply installs a profile-specific managed Lua
module at the end of the active Hyprland Lua entry file and reloads the config.
Removing a managed replacement restores its original binding. Groups that share one
chord can be edited in the source to preserve their ordering. The editor also
supports command and script actions, app selection, dispatchers, synthetic shortcuts,
submaps, dispatcher sequences and Lua callbacks.

Open the graphical system overview with `lunara device` or search for Device in the
launcher. It uses Fastfetch for the distribution logo and system details.

### SDDM theme

Preview Lunara's greeter with `sddm-greeter-qt6 --test-mode --theme assets/sddm/lunara`.
Run `bash scripts/install-sddm-theme.sh --preview` to preview the current Lunara lock appearance.
Run `bash scripts/install-sddm-theme.sh` to install that appearance for SDDM's next start. Run it again to sync later changes to wallpaper, palette, or lock settings. The greeter uses a still frame for a video wallpaper.
Press F2 or hover the bottom-right corner to open session and user options.

### Compositor glass

Appearance → Glass controls blur for shell surfaces and desktop widgets separately.
For Hyprglass, enable layer effects in the plugin and whitelist `lunara-island`,
`lunara-overlay`, `lunara-desktop-menu`, and `lunara-widgets` with `mask_mode = "region"`.
Use a separate Hyprglass preset with `xray = true` for `lunara-island` to
keep the notch sampling the wallpaper and background layers as apps move beneath it.
