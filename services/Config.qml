pragma Singleton
import Quickshell
import ".."
import Quickshell.Io
import QtQuick

// Single source of truth for everything persisted. Components read Config.*
// and call a setter; the FileView writes config.json atomically.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/lunara"
    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || home + "/.cache") + "/lunara"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/lunara"
    readonly property string configPath: configDir + "/config.json"
    readonly property var appTheme: adapter.appTheme

    signal saved()
    signal saveFailed()
    property bool saveError: false
    property var pendingSave: []
    property var activeSave: null
    property var pendingValues: ({})
    property var persistedValues: ({})

    function snapshot() {
        const values = {};
        for (const key of Object.keys(adapter).sort()) {
            const value = adapter[key];
            if (key !== "objectName" && value !== undefined && typeof value !== "function")
                values[key] = value;
        }
        return values;
    }

    property string theme: adapter.theme || "catppuccin-mocha-mint"
    property string accentOverride: adapter.accentOverride || ""
    readonly property bool seasonalThemes: adapter.seasonalThemes
    readonly property bool snowParticles: adapter.snowParticles
    readonly property bool snowInteractions: adapter.snowInteractions
    readonly property int snowRateMin: 1100
    readonly property int snowRateMax: snowRateMin * 5
    readonly property int snowSpawnRate: root.number(adapter.snowSpawnRate, snowRateMin, snowRateMin, snowRateMax)
    readonly property real snowSizeMin: 1
    readonly property real snowSizeMax: 8
    readonly property point defaultSnowSizeRange: Qt.point(1.1, 4.2)
    readonly property point snowSizeRange: {
        const saved = adapter.snowSizeRange;
        if (saved?.length !== 2 || !Number.isFinite(saved[0]) || !Number.isFinite(saved[1]))
            return defaultSnowSizeRange;

        const first = Math.max(snowSizeMin, Math.min(snowSizeMax, saved[0]));
        const second = Math.max(snowSizeMin, Math.min(snowSizeMax, saved[1]));
        return Qt.point(Math.min(first, second), Math.max(first, second));
    }
    readonly property string lastSettingsTab: adapter.lastSettingsTab || "appearance"
    property string fontFamily: adapter.fontFamily || ""
    property int radius: Number(adapter.radius) || 0
    // Per-role rounding. 0 means "derive from radius" so a single control still
    // moves the whole shell; a positive value pins that role.
    property int radiusPanel: Number(adapter.radiusPanel) || 0
    property int radiusCard: Number(adapter.radiusCard) || 0
    property int radiusMenu: Number(adapter.radiusMenu) || 0
    readonly property bool blurSurfaces: adapter.blurSurfaces
    readonly property bool blurDesktopWidgets: adapter.blurDesktopWidgets
    property bool showScreenCorners: adapter.showScreenCorners === true
    property int screenCornerRadius: root.number(adapter.screenCornerRadius, 24, 6, 64)

    property string wallpaperDir: cleanDir(expand(adapter.wallpaperDir ? adapter.wallpaperDir : "~/Pictures/Wallpapers"))
    property string wallpaper: expand(adapter.wallpaper || "")
    property string wallpaperMotion: adapter.wallpaperMotion === "loop" ? "loop" : "reveal"
    readonly property bool desktopSpanWidgets: adapter.desktopSpanWidgets === true
    property bool wallpaperPlayFullscreen: adapter.wallpaperPlayFullscreen === true
    property string wallpaperTransition: adapter.wallpaperTransition || "fade"
    readonly property var wallpaperTransitions: adapter.wallpaperTransitions
    readonly property bool reduceMotion: adapter.reduceMotion
    readonly property bool liveWidgetPalette: adapter.liveWidgetPalette !== false
    property bool wallpaperReducedMotion: adapter.wallpaperReducedMotion === true
    property int slideshowMinutes: Number(adapter.slideshowMinutes) || 0
    // Matugen palette source. Light palettes are a different derivation, not
    // an inverted dark palette.
    property string matugenMode: adapter.matugenMode === "light" ? "light" : "dark"

    property bool barFloating: adapter.barFloating !== false
    property int barHeight: Number(adapter.barHeight) || 36
    property int barMargin: adapter.barMargin !== undefined ? Number(adapter.barMargin) : 6
    property bool barReserve: adapter.barReserve !== false
    property string barPosition: adapter.barPosition === "bottom" ? "bottom" : "top"
    property bool showWorkspaces: adapter.showWorkspaces !== false
    property bool showClock: adapter.showClock !== false
    property bool showMedia: adapter.showMedia !== false
    property bool showBattery: adapter.showBattery !== false
    property bool showBatteryPercent: adapter.showBatteryPercent !== false
    property bool showNetwork: adapter.showNetwork !== false
    property bool showVolume: adapter.showVolume !== false
    property bool showPower: adapter.showPower !== false
    property bool showNotifications: adapter.showNotifications !== false
    property bool notificationBanners: adapter.notificationBanners !== false
    property bool lowPriorityBanners: adapter.lowPriorityBanners !== false
    property bool mediaBanners: adapter.mediaBanners !== false
    property bool systemPopups: adapter.systemPopups !== false
    property int notificationSeconds: root.number(adapter.notificationSeconds, 5, 3, 12)
    property bool dnd: adapter.dnd === true
    property bool integrateHyprland: adapter.integrateHyprland === true

    // Clock module. The format is built from two switches so the UI can offer
    // "24-hour" and "show seconds" independently, as requested in bug 8b.
    property bool clock24Hour: adapter.clock24Hour !== false
    property bool clockShowSeconds: adapter.clockShowSeconds === true
    readonly property string clockFormat: timeFormat(clock24Hour, clockShowSeconds)

    function timeFormat(use24Hour, showSeconds) {
        return (use24Hour ? "HH" : "hh") + ":mm" + (showSeconds ? ":ss" : "") + (use24Hour ? "" : " AP");
    }

    property int launcherWidth: Number(adapter.launcherWidth) || 760
    property bool launcherPreview: adapter.launcherPreview !== false
    // "list" is the compact command list; "grid" is the macOS Launchpad-style
    // icon grid with labels under each tile.
    property string launcherStyle: adapter.launcherStyle === "grid" ? "grid" : "list"
    property string launcherTerminal: adapter.launcherTerminal || "kitty"
    property string launcherHistory: adapter.launcherHistory || "{}"
    // JSON object of keybind-id -> combo overrides, written by services/Keybinds.
    property string keybinds: adapter.keybinds || "{}"

    // The lock screen is part of the shell, so its look is persisted here like
    // every other surface. Background "theme" replaces the wallpaper with the
    // theme base colour; the blur and dim are percentages.
    property string lockBackground: ["theme", "custom"].includes(adapter.lockBackground) ? adapter.lockBackground : "wallpaper"
    property string lockWallpaper: root.expand(adapter.lockWallpaper || "")
    property int lockBlur: root.number(adapter.lockBlur, 45, 0, 80)
    property int lockDim: root.number(adapter.lockDim, 55, 0, 85)
    property string lockAlign: ["left", "right"].includes(adapter.lockAlign) ? adapter.lockAlign : "center"
    readonly property bool shareSurfaceLayouts: adapter.shareSurfaceLayouts
    property string canvasLayouts: adapter.canvasLayouts || "{}"
    property string weatherLocation: adapter.weatherLocation || ""
    property string weatherLabel: adapter.weatherLabel || ""
    readonly property string temperatureUnit: adapter.temperatureUnit === "fahrenheit" ? "fahrenheit" : "celsius"
    property bool lockMinimal: adapter.lockMinimal !== false
    property bool lockShowAvatar: adapter.lockShowAvatar !== false
    property bool lockShowMedia: adapter.lockShowMedia !== false
    property bool lockShowPower: adapter.lockShowPower !== false
    property bool lockShowSeconds: adapter.lockShowSeconds === true

    function expand(path) {
        const p = String(path || "");
        if (p === "~")
            return root.home;
        if (p.indexOf("~/") === 0)
            return root.home + p.slice(1);
        return p;
    }

    function cleanDir(path) {
        const p = String(path || "");
        if (p.length <= 1)
            return p;
        return p.replace(/\/+$/, "");
    }

    // Integer preference with a fallback for configs written before the key
    // existed. Number(undefined) is NaN, so a plain clamp is not enough.
    function number(value, fallback, min, max) {
        const n = Number(value);
        if (!isFinite(n))
            return fallback;
        return Math.round(Math.max(min, Math.min(max, n)));
    }

    function save(callback, keys) {
        if (!file.loaded) {
            if (callback)
                callback(false);
            saveError = true;
            saveFailed();
            return false;
        }
        pendingSave = pendingSave.concat([callback || null]);
        const values = snapshot();
        const changed = keys || Object.keys(values).filter(key =>
            JSON.stringify(values[key]) !== JSON.stringify(persistedValues[key]));
        const next = Object.assign({}, pendingValues);
        for (const key of changed)
            next[key] = values[key];
        pendingValues = next;
        Qt.callLater(writePending);
        return true;
    }

    function writePending() {
        if (activeSave !== null || pendingSave.length === 0)
            return;
        const before = {};
        const values = {};
        for (const key of Object.keys(pendingValues)) {
            if (JSON.stringify(pendingValues[key]) === JSON.stringify(persistedValues[key]))
                continue;
            before[key] = persistedValues[key];
            values[key] = pendingValues[key];
        }
        activeSave = { callbacks: pendingSave, values };
        pendingSave = [];
        pendingValues = {};
        if (!Object.keys(values).length) {
            completeSave(true);
        } else {
            configWriter.payload = JSON.stringify({ before, values });
            configWriter.running = true;
        }
    }

    function completeSave(ok) {
        if (activeSave === null)
            return;
        const finished = activeSave;
        activeSave = null;
        if (ok)
            persistedValues = Object.assign({}, persistedValues, finished.values);
        for (const callback of finished.callbacks) {
            if (callback)
                callback(ok);
        }
        saveError = !ok;
        if (ok)
            saved();
        else
            saveFailed();
        Qt.callLater(writePending);
        if (ok && Object.keys(finished.values).length)
            Qt.callLater(() => { if (!root.activeSave && !root.pendingSave.length) file.reload(); });
    }

    // Works for any key declared on the JsonAdapter below. QML QObject property
    // access by name is supported (verified on 0.3.2).
    function setValue(key, value, callback) {
        if (adapter[key] === undefined)
            return false;
        adapter[key] = value;
        return save(callback, [key]);
    }

    function setEditorValues(values, callback) {
        const supported = ["canvasLayouts", "desktopSpanWidgets", "wallpaperMotion", "wallpaperPlayFullscreen", "wallpaperTransitions", "wallpaperReducedMotion", "wallpaper", "lockWallpaper", "lockBackground", "lockAlign",
            "lockBlur", "lockDim", "lockMinimal", "lockShowAvatar", "lockShowMedia", "lockShowPower", "lockShowSeconds",
            "weatherLocation", "weatherLabel", "shareSurfaceLayouts"];
        const before = {};
        const written = {};
        for (const key of supported) {
            if (values[key] === undefined || adapter[key] === values[key])
                continue;
            before[key] = adapter[key];
            written[key] = key === "wallpaper" || key === "lockWallpaper" ? root.expand(values[key]) : values[key];
            adapter[key] = written[key];
        }
        if (Object.keys(before).length > 0) {
            save(callback ? ok => {
                if (!ok) {
                    for (const key of Object.keys(before)) {
                        if (adapter[key] === written[key])
                            adapter[key] = before[key];
                    }
                }
                callback(ok);
            } : null, Object.keys(written));
        } else if (callback) {
            callback(true);
        }
    }

    function toggleValue(key) {
        root.setValue(key, !adapter[key]);
    }

    function setTheme(id) {
        if (String(id) !== "")
            root.setValue("theme", String(id));
    }

    function setAccentOverride(value) {
        root.setValue("accentOverride", String(value || ""));
    }

    function setWallpaper(path) {
        root.setValue("wallpaper", root.expand(path));
    }

    function setWallpaperDir(path) {
        root.setValue("wallpaperDir", root.cleanDir(String(path || "~/Pictures/Wallpapers")));
    }

    function setSlideshow(minutes) {
        root.setValue("slideshowMinutes", Math.max(0, Number(minutes) || 0));
    }

    function cycleSlideshow() {
        const steps = [0, 5, 15, 30, 60];
        const i = steps.indexOf(root.slideshowMinutes);
        root.setSlideshow(steps[(i + 1) % steps.length]);
    }

    Process {
        id: configWriter
        property string payload: ""
        command: ["python3", Quickshell.shellPath("scripts/save-config.py"), root.configPath, root.stateDir, payload]
        stderr: StdioCollector { id: writerError }
        onExited: (code) => {
            if (code !== 0)
                console.warn("Lunara settings:", writerError.text.trim());
            root.completeSave(code === 0);
        }
    }

    FileView {
        id: file
        path: root.configPath
        watchChanges: true
        atomicWrites: true
        onFileChanged: if (root.activeSave === null && !root.pendingSave.length) reload()
        onLoaded: {
            root.persistedValues = root.snapshot();
            const latest = Object.assign({}, root.activeSave?.values, root.pendingValues);
            for (const key of Object.keys(latest))
                adapter[key] = latest[key];
            root.migrate();
        }
        onLoadFailed: root.migrate()

        JsonAdapter {
            id: adapter
            property var appTheme: ({ enabled: false })
            property string theme: "catppuccin-mocha-mint"
            property string accentOverride: ""
            property bool seasonalThemes: false
            property bool snowParticles: false
            property bool snowInteractions: false
            property int snowSpawnRate: root.snowRateMin
            property var snowSpawnRange: null
            property var snowSizeRange: null
            property string lastSettingsTab: "appearance"
            property string fontFamily: ""
            property int radius: 0
            property int radiusPanel: 0
            property int radiusCard: 0
            property int radiusMenu: 0
            property bool blurSurfaces: true
            property bool blurDesktopWidgets: false
            property bool showScreenCorners: false
            property int screenCornerRadius: 24

            property string wallpaperDir: ""
            property string wallpaper: ""
            property string wallpaperMotion: "reveal"
            property bool desktopSpanWidgets: false
            property bool wallpaperPlayFullscreen: false
            property string wallpaperTransition: "fade"
            property var wallpaperTransitions: null
            property bool liveWidgetPalette: true
            property bool wallpaperReducedMotion: false
            property bool reduceMotion: false
            property int slideshowMinutes: 0
            property string matugenMode: "dark"

            property bool barFloating: true
            property int barHeight: 36
            property int barMargin: 6
            property bool barReserve: true
            property string barPosition: "top"
            property bool showWorkspaces: true
            property bool showClock: true
            property bool showMedia: true
            property bool showBattery: true
            property bool showBatteryPercent: true
            property bool showNetwork: true
            property bool showVolume: true
            property bool showPower: true
            property bool showNotifications: true
            property bool notificationBanners: true
            property bool lowPriorityBanners: true
            property bool mediaBanners: true
            property bool systemPopups: true
            property int notificationSeconds: 5
            property bool dnd: false
            property bool integrateHyprland: false
            property bool clock24Hour: true
            property bool clockShowSeconds: false

            property string lockBackground: "wallpaper"
            property string lockWallpaper: ""
            property int lockBlur: 45
            property int lockDim: 55
            property string lockAlign: "center"
            property bool shareSurfaceLayouts: false
            property string canvasLayouts: "{}"
            property string weatherLocation: ""
            property string weatherLabel: ""
            property string temperatureUnit: "celsius"
            property bool lockMinimal: true
            property bool lockShowAvatar: true
            property bool lockShowMedia: true
            property bool lockShowPower: true
            property bool lockShowSeconds: false

            property int launcherWidth: 760
            property bool launcherPreview: true
            property string launcherStyle: "list"
            property string launcherTerminal: "kitty"
            property string launcherHistory: "{}"
            property string keybinds: "{}"
        }
    }

    // Idempotent. Runs on both load success and failure so a missing config
    // still produces a usable shell.
    function migrate() {
        let changed = false;

        const legacy = {
            mocha: "catppuccin-mocha-mint",
            macchiato: "catppuccin-macchiato",
            frappe: "catppuccin-frappe",
            latte: "catppuccin-latte"
        };
        if (legacy[adapter.theme]) {
            adapter.theme = legacy[adapter.theme];
            changed = true;
        }
        if (!adapter.theme) {
            adapter.theme = "catppuccin-mocha-mint";
            changed = true;
        }

        if (!adapter.wallpaperDir) {
            adapter.wallpaperDir = "~/Pictures/Wallpapers";
            changed = true;
        }

        const current = String(adapter.wallpaper || "");
        if (current.endsWith("/")) {
            if (root.cleanDir(current) !== adapter.wallpaperDir) {
                adapter.wallpaperDir = root.cleanDir(current);
                changed = true;
            }
            adapter.wallpaper = "";
            changed = true;
        }

        if (adapter.barHeight <= 0) {
            adapter.barHeight = 36;
            changed = true;
        }
        if (adapter.barMargin < 0) {
            adapter.barMargin = 0;
            changed = true;
        }
        if (adapter.barPosition !== "bottom") {
            adapter.barPosition = "top";
        }
        if (adapter.launcherWidth <= 0) {
            adapter.launcherWidth = 760;
            changed = true;
        }
        if (!adapter.launcherTerminal) {
            adapter.launcherTerminal = "kitty";
            changed = true;
        }
        const rateRange = adapter.snowSpawnRange;
        if (rateRange?.length === 2 && Number.isFinite(rateRange[0]) && Number.isFinite(rateRange[1])) {
            const low = root.number(rateRange[0], snowSpawnRate, snowRateMin, snowRateMax);
            const high = root.number(rateRange[1], snowSpawnRate, snowRateMin, snowRateMax);
            adapter.snowSpawnRate = Math.round((low + high) / 2);
            adapter.snowSpawnRange = null;
            if (!changed)
                root.save(null, ["snowSpawnRate", "snowSpawnRange"]);
        }
        if (changed)
            root.save();
    }
}
