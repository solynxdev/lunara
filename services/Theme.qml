pragma Singleton
import Quickshell
import ".."
import Quickshell.Io
import QtQuick

// Theme service. Discovers themes/*.json, resolves the active one, and exposes
// semantic tokens. Colours are writable on purpose: a ColorAnimation Behavior
// makes every theme switch a cross-fade instead of a hard snap.
Singleton {
    id: root

    readonly property string cachePath: Config.cacheDir + "/matugen.json"
    readonly property string normalizer: Quickshell.shellPath("scripts/matugen-theme.py")
    readonly property string exporter: Quickshell.shellPath("scripts/export-app-theme.py")

    property var themes: []
    property string activeId: "catppuccin-mocha-mint"
    property string activeName: "Catppuccin Mocha Mint"
    property bool isMatugen: false
    property bool wallpaperPaletteRequested: false
    property bool matugenAvailable: false
    property string matugenStatus: ""
    property bool loading: true
    property bool ready: false
    property int revision: 0
    property bool exporting: false
    property bool exportQueued: false
    property int requestedExport: 0
    property int runningExport: 0
    property int completedExport: 0
    signal exportFinished(int code, int request)
    property string exportError: ""
    property string exportPayload: ""
    property string lastExportPayload: ""
    property bool generationQueued: false
    property string generationWallpaper: ""
    property string generationMode: "dark"
    property string cachedWallpaper: ""
    property var queuedWallpaperPalette: null
    property var lateWallpaperPalette: null
    property var targetPalette: null
    // The matugen palette as it exists on disk, independent of the active
    // theme. Theme cards read this so the Matugen preview shows generated
    // colours instead of borrowing the current theme.
    property var matugenPreview: null

    property color base: "#11111b"
    property color mantle: "#181825"
    property color surface: "#1e1e2e"
    property color surface2: "#313244"
    property color text: "#cdd6f4"
    property color muted: "#a6adc8"
    property color faint: "#6c7086"
    property color line: "#313244"
    property color accent: "#c4ffb0"
    property color accentText: "#11111b"
    property color red: "#f38ba8"
    property color pink: "#f5c2e7"
    property color green: "#a6e3a1"
    property color yellow: "#f9e2af"
    property color blue: "#89b4fa"
    property color mauve: "#cba6f7"
    property color peach: "#fab387"
    property color teal: "#94e2d5"
    property bool light: false

    // The tonal layer new surfaces read. Matugen themes carry the real
    // generated roles; built-in themes derive an equivalent set from their
    // Catppuccin palette so every theme has containers, a surface ladder and
    // readable on-colours instead of one accent on gray glass.
    property color m3Primary: "#c4ffb0"
    property color m3OnPrimary: "#11111b"
    property color m3PrimaryContainer: "#2b4a2c"
    property color m3OnPrimaryContainer: "#c4ffb0"
    property color m3Secondary: "#89b4fa"
    property color m3OnSecondary: "#11111b"
    property color m3SecondaryContainer: "#26344d"
    property color m3OnSecondaryContainer: "#c3d6ff"
    property color m3Tertiary: "#f9e2af"
    property color m3OnTertiary: "#11111b"
    property color m3TertiaryContainer: "#473f2a"
    property color m3OnTertiaryContainer: "#ffe6b3"
    property color m3Error: "#f38ba8"
    property color m3OnError: "#11111b"
    property color m3ErrorContainer: "#4a2430"
    property color m3OnErrorContainer: "#ffd9e2"
    property color m3SurfaceLowest: "#11111b"
    property color m3SurfaceLow: "#181825"
    property color m3Surface: "#1e1e2e"
    property color m3SurfaceHigh: "#313244"
    property color m3SurfaceHighest: "#45475a"
    property color m3Background: "#1e1e2e"
    property color m3InverseSurface: "#cdd6f4"
    property color m3SurfaceBright: "#2a2a3c"
    property color m3OnSurface: "#cdd6f4"
    property color m3OnSurfaceVariant: "#a6adc8"
    property color m3Outline: "#7f849c"
    property color m3OutlineVariant: "#313244"
    property color m3Scrim: Qt.rgba(0.067, 0.067, 0.106, 0.72)
    property color m3Shadow: Qt.rgba(0.043, 0.043, 0.067, 0.55)

    Behavior on m3OnPrimary { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3Secondary { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3OnSecondary { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3Tertiary { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3OnTertiary { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3Error { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3OnError { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3Primary { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3PrimaryContainer { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3OnPrimaryContainer { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3SecondaryContainer { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3OnSecondaryContainer { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3TertiaryContainer { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3OnTertiaryContainer { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3ErrorContainer { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3OnErrorContainer { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3SurfaceLowest { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3SurfaceLow { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3Surface { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3SurfaceHigh { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3SurfaceHighest { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3Background { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3InverseSurface { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3SurfaceBright { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3OnSurface { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3OnSurfaceVariant { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3Outline { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on m3OutlineVariant { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }

    Behavior on base { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on mantle { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on surface { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on surface2 { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on text { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on muted { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on faint { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on line { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on accent { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on red { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on pink { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on green { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on yellow { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on blue { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on mauve { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on peach { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }
    Behavior on teal { ColorAnimation { duration: Motion.slow; easing.type: Motion.easeInOut } }

    readonly property color accentSoft: Qt.rgba(accent.r, accent.g, accent.b, light ? 0.16 : 0.14)
    readonly property color overlay: light ? Qt.rgba(0.12, 0.12, 0.16, 0.38) : Qt.rgba(0, 0, 0, 0.58)
    // Match the user's Hyprland shadow-only border palette: inactive uses
    // base at alpha 0x35, active uses a half accent/base mix at alpha 0x22.
    // Same base colour and weight as Hyprland's shadow-only borders. The
    // lighter token is the resting state; hover matches an active window.
    readonly property color shadow: Qt.rgba(17 / 255, 17 / 255, 27 / 255, 0x80 / 255)
    readonly property color shadowStrong: Qt.rgba(17 / 255, 17 / 255, 27 / 255, 0xb3 / 255)
    readonly property color shadowEdge: shadow
    readonly property color shadowAccent: Qt.rgba(
        (accent.r + 17 / 255) / 2,
        (accent.g + 17 / 255) / 2,
        (accent.b + 27 / 255) / 2,
        34 / 255)

    readonly property color glassShell: light
        ? Qt.rgba(surface.r, surface.g, surface.b, 0.96) : Qt.rgba(mantle.r, mantle.g, mantle.b, 0.74)
    readonly property color glassPanel: light
        ? Qt.rgba(m3SurfaceLow.r, m3SurfaceLow.g, m3SurfaceLow.b, 0.91)
        : Qt.rgba(m3SurfaceHigh.r, m3SurfaceHigh.g, m3SurfaceHigh.b, 0.32)
    readonly property color glassPanelHover: light
        ? Qt.rgba(m3SurfaceHigh.r, m3SurfaceHigh.g, m3SurfaceHigh.b, 0.95)
        : Qt.rgba(m3SurfaceHighest.r, m3SurfaceHighest.g, m3SurfaceHighest.b, 0.54)
    readonly property color glassInset: light
        ? Qt.rgba(m3SurfaceHigh.r, m3SurfaceHigh.g, m3SurfaceHigh.b, 0.86)
        : Qt.rgba(base.r, base.g, base.b, 0.29)
    readonly property color glassBorder: light
        ? Qt.rgba(0.16, 0.19, 0.24, 0.17) : Qt.rgba(0.94, 0.97, 1, 0.16)
    readonly property color glassLight: Qt.rgba(0.93, 0.96, 1, light ? 0.22 : 0.10)
    readonly property color glassScrim: Qt.rgba(
        base.r, base.g, base.b, light ? 0.14 : 0.22)
    readonly property color touchLight: light
        ? Qt.rgba(0.15, 0.19, 0.25, 0.09) : Qt.rgba(0.94, 0.97, 1, 0.12)

    readonly property int radius: Math.max(0, Config.radius)
    // Semantic rounding ladder, the same idea as Caelestia's
    // medium/large/extraLarge/full rungs: every surface picks a role instead of
    // hard-coding a number, so the bar, panels and inner cards can differ.
    // Bar/pill corners stay capsule-shaped and ignore these.
    readonly property int radiusPanel: Config.radiusPanel > 0
        ? Config.radiusPanel
        : (radius === 0 ? 0 : radius + 12)
    readonly property int radiusCard: Config.radiusCard > 0
        ? Config.radiusCard
        : (radius === 0 ? 0 : Math.max(6, radius - 2))
    readonly property int radiusMenu: Config.radiusMenu > 0
        ? Config.radiusMenu
        : radius
    readonly property int radiusLarge: radiusPanel
    readonly property int barHeight: Config.barHeight > 0 ? Config.barHeight : 36
    readonly property int spaceXSmall: 4
    readonly property int gap: 8
    readonly property int spaceSmall: 12
    readonly property int spaceMedium: 16
    readonly property int spaceLarge: 24
    readonly property int spaceXLarge: 32
    readonly property int controlHeight: 40
    FontLoader {
        id: uiFace
        source: Qt.resolvedUrl("../assets/fonts/GoogleSansFlex.ttf")
    }

    FontLoader {
        id: roundedFace
        source: Qt.resolvedUrl("../assets/fonts/Fredoka.ttf")
    }

    readonly property string defaultFont: uiFace.status === FontLoader.Ready ? uiFace.name : "Inter Variable"
    readonly property string font: Config.fontFamily || defaultFont
    readonly property string iconFont: "JetBrainsMono Nerd Font"
    readonly property string monoFont: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 12
    readonly property int fontSizeSmall: 11
    readonly property int fontSizeLarge: 14

    readonly property string displayFont: Config.fontFamily
        || (roundedFace.status === FontLoader.Ready ? roundedFace.name : font)
    readonly property int displayWeight: Font.Bold
    readonly property var displayAxes: displayFont === roundedFace.name ? ({ wght: 700 }) : ({})

    // Material shape families. New surfaces pick a family, not a number.
    readonly property int radiusXs: 8
    readonly property int radiusSm: 12
    readonly property int radiusMd: 16
    readonly property int radiusLg: 24
    readonly property int radiusXl: 28
    readonly property int radiusFull: 999

    // Type scale in px. Body text never goes below `captionSize`.
    readonly property int displaySize: 72
    readonly property int headlineSize: 32
    readonly property int titleSize: 22
    readonly property int bodySize: 14
    readonly property int labelSize: 12
    readonly property int captionSize: 11
    readonly property int weightLight: Font.Light
    readonly property int weightRegular: Font.Normal
    readonly property int weightMedium: Font.Medium
    readonly property int weightSemibold: Font.DemiBold
    // Micro-label tracking only; sans body text stays at 0.
    readonly property real labelTracking: 0.4

    readonly property var dynamicThemes: themes.filter(theme => theme.matugen === true)
    readonly property var presetThemes: themes.filter(theme => !theme.matugen && theme.seasonal !== true)
    readonly property var seasonalThemes: themes.filter(theme => !theme.matugen && theme.seasonal === true)
    readonly property var selectableThemes: themes.filter(theme => Config.seasonalThemes || theme.seasonal !== true)

    function fallbackTheme() {
        return {
            id: "catppuccin-mocha-mint",
            name: "Catppuccin Mocha Mint",
            dark: true,
            accent: "#c4ffb0",
            accentText: "#11111b",
            colors: {
                base: "#1e1e2e", mantle: "#181825", crust: "#11111b",
                text: "#cdd6f4", subtext0: "#a6adc8", subtext1: "#bac2de",
                surface0: "#313244", surface1: "#45475a", surface2: "#585b70",
                overlay0: "#6c7086", overlay1: "#7f849c", overlay2: "#9399b2",
                green: "#a6e3a1", red: "#f38ba8", yellow: "#f9e2af",
                blue: "#89b4fa", mauve: "#cba6f7", teal: "#94e2d5",
                peach: "#fab387", pink: "#f5c2e7"
            }
        };
    }

    // Choose the higher-contrast foreground for a user-specified accent.
    function onAccentColor(color) {
        const channels = [1, 3, 5].map(index => parseInt(color.slice(index, index + 2), 16) / 255)
            .map(channel => channel <= 0.04045 ? channel / 12.92 : Math.pow((channel + 0.055) / 1.055, 2.4));
        const luminance = channels[0] * 0.2126 + channels[1] * 0.7152 + channels[2] * 0.0722;
        return luminance > 0.179 ? "#000000" : "#ffffff";
    }

    // Blend two "#rrggbb" colours for derived tonal roles.
    function mixHex(from, to, amount) {
        if (!from || !to || from.charAt(0) !== "#" || to.charAt(0) !== "#")
            return from;
        const a = [1, 3, 5].map((i) => parseInt(from.substr(i, 2), 16));
        const b = [1, 3, 5].map((i) => parseInt(to.substr(i, 2), 16));
        let out = "#";
        for (let i = 0; i < 3; i++) {
            const v = Math.round(a[i] + (b[i] - a[i]) * amount);
            out += ("0" + v.toString(16)).slice(-2);
        }
        return out;
    }

    function resolve(theme) {
        const fallback = fallbackTheme();
        const colors = (theme && theme.colors) ? theme.colors : fallback.colors;
        const light = theme ? theme.dark === false : false;
        const textColor = colors.text || fallback.colors.text;
        // Light palettes put overlay1 at roughly 3.8:1 on the surface, which is
        // too weak for 9 px labels. Nudge faint toward body text so secondary
        // information stays readable in daylight themes.
        const rawFaint = colors.overlay1 || colors.overlay0 || fallback.colors.overlay0;
        const faint = light ? root.mixHex(rawFaint, textColor, 0.4) : rawFaint;
        const customAccent = /^#[0-9a-fA-F]{6}$/.test(Config.accentOverride);
        const accent = customAccent ? Config.accentOverride
            : (theme.accent || colors.green || colors.mauve || fallback.accent);
        const accentForeground = customAccent
            ? root.onAccentColor(accent) : (theme.accentText || colors.crust || fallback.accentText);
        const surfaceBase = colors.base || fallback.colors.base;
        const dark = !light;
        // Containers are accent tints toward the surface. In dark themes that
        // is a deep, low-luminance plate; in light themes a pale wash. Both
        // keep the accent readable as primary instead of using alpha.
        const container = (source, amount) => root.mixHex(
            source, surfaceBase, amount === undefined ? (dark ? 0.78 : 0.82) : amount);
        const onContainer = (source) => root.mixHex(
            source, textColor, dark ? 0.45 : 0.55);
        const given = (theme && theme.roles) ? theme.roles : {};
        const role = (name) => given[name] || "";

        return {
            base: colors.crust || fallback.colors.crust,
            mantle: colors.mantle || fallback.colors.mantle,
            surface: surfaceBase,
            surface2: colors.surface0 || fallback.colors.surface0,
            text: textColor,
            muted: colors.subtext1 || colors.subtext0 || fallback.colors.subtext0,
            faint: faint,
            line: colors.surface0 || colors.surface1 || fallback.colors.surface1,
            accent: accent,
            accentText: accentForeground,
            red: colors.red || fallback.colors.red,
            pink: colors.pink || fallback.colors.pink,
            green: colors.green || fallback.colors.green,
            yellow: colors.yellow || fallback.colors.yellow,
            blue: colors.blue || fallback.colors.blue,
            mauve: colors.mauve || fallback.colors.mauve,
            peach: colors.peach || fallback.colors.peach,
            teal: colors.teal || fallback.colors.teal,
            light: light,
            m3Primary: (customAccent ? "" : role("primary")) || accent,
            m3OnPrimary: (customAccent ? "" : role("on_primary")) || accentForeground,
            m3PrimaryContainer: (customAccent ? "" : role("primary_container")) || container(accent),
            m3OnPrimaryContainer: (customAccent ? "" : role("on_primary_container"))
                || (customAccent ? root.onAccentColor(container(accent)) : onContainer(accent)),
            m3Secondary: role("secondary") || colors.blue || fallback.colors.blue,
            m3OnSecondary: role("on_secondary") || (dark ? "#11111b" : "#ffffff"),
            m3SecondaryContainer: role("secondary_container")
                || container(colors.blue || fallback.colors.blue),
            m3OnSecondaryContainer: role("on_secondary_container")
                || onContainer(colors.blue || fallback.colors.blue),
            m3Tertiary: role("tertiary") || colors.yellow || fallback.colors.yellow,
            m3OnTertiary: role("on_tertiary") || (dark ? "#11111b" : "#ffffff"),
            m3TertiaryContainer: role("tertiary_container")
                || container(colors.yellow || fallback.colors.yellow),
            m3OnTertiaryContainer: role("on_tertiary_container")
                || onContainer(colors.yellow || fallback.colors.yellow),
            m3Error: role("error") || colors.red || fallback.colors.red,
            m3OnError: role("on_error") || (dark ? "#11111b" : "#ffffff"),
            m3ErrorContainer: role("error_container")
                || container(colors.red || fallback.colors.red),
            m3OnErrorContainer: role("on_error_container")
                || onContainer(colors.red || fallback.colors.red),
            m3SurfaceLowest: role("surface_container_lowest")
                || colors.crust || fallback.colors.crust,
            m3SurfaceLow: role("surface_container_low")
                || colors.mantle || fallback.colors.mantle,
            m3Surface: role("surface_container") || surfaceBase,
            m3SurfaceHigh: role("surface_container_high")
                || colors.surface0 || fallback.colors.surface0,
            m3SurfaceHighest: role("surface_container_highest")
                || colors.surface1 || fallback.colors.surface1,
            m3Background: role("surface") || surfaceBase,
            m3InverseSurface: role("inverse_surface") || textColor,
            m3SurfaceBright: role("surface_bright")
                || root.mixHex(surfaceBase, textColor, 0.10),
            m3OnSurface: role("on_surface") || textColor,
            m3OnSurfaceVariant: role("on_surface_variant") || colors.subtext0
                || fallback.colors.subtext0,
            m3Outline: role("outline") || colors.overlay1
                || fallback.colors.overlay1,
            m3OutlineVariant: role("outline_variant") || colors.surface1
                || fallback.colors.surface1
        };
    }

    function applyTheme(theme) {
        if (!theme)
            return;
        const palette = resolve(theme);
        // Keep the resolved palette for the exporter. The color properties
        // below animate, so reading them back would sample mid-transition.
        targetPalette = palette;
        activeId = theme.id || "catppuccin-mocha-mint";
        activeName = theme.name || activeId;
        isMatugen = theme.matugen === true;
        base = palette.base;
        mantle = palette.mantle;
        surface = palette.surface;
        surface2 = palette.surface2;
        text = palette.text;
        muted = palette.muted;
        faint = palette.faint;
        line = palette.line;
        accent = palette.accent;
        accentText = palette.accentText;
        red = palette.red;
        pink = palette.pink;
        green = palette.green;
        yellow = palette.yellow;
        blue = palette.blue;
        mauve = palette.mauve;
        peach = palette.peach;
        teal = palette.teal;
        light = palette.light;
        m3Primary = palette.m3Primary;
        m3OnPrimary = palette.m3OnPrimary;
        m3PrimaryContainer = palette.m3PrimaryContainer;
        m3OnPrimaryContainer = palette.m3OnPrimaryContainer;
        m3Secondary = palette.m3Secondary;
        m3OnSecondary = palette.m3OnSecondary;
        m3SecondaryContainer = palette.m3SecondaryContainer;
        m3OnSecondaryContainer = palette.m3OnSecondaryContainer;
        m3Tertiary = palette.m3Tertiary;
        m3OnTertiary = palette.m3OnTertiary;
        m3TertiaryContainer = palette.m3TertiaryContainer;
        m3OnTertiaryContainer = palette.m3OnTertiaryContainer;
        m3Error = palette.m3Error;
        m3OnError = palette.m3OnError;
        m3ErrorContainer = palette.m3ErrorContainer;
        m3OnErrorContainer = palette.m3OnErrorContainer;
        m3SurfaceLowest = palette.m3SurfaceLowest;
        m3SurfaceLow = palette.m3SurfaceLow;
        m3Surface = palette.m3Surface;
        m3SurfaceHigh = palette.m3SurfaceHigh;
        m3SurfaceHighest = palette.m3SurfaceHighest;
        m3Background = palette.m3Background;
        m3InverseSurface = palette.m3InverseSurface;
        m3SurfaceBright = palette.m3SurfaceBright;
        m3OnSurface = palette.m3OnSurface;
        m3OnSurfaceVariant = palette.m3OnSurfaceVariant;
        m3Outline = palette.m3Outline;
        m3OutlineVariant = palette.m3OutlineVariant;
        revision++;
        ready = true;
        scheduleExport();
    }

    // Hand the resolved (not animated) palette to the exporter so every app
    // agrees with what the shell is drawing. Repeated applyTheme calls with
    // the same palette are ignored.
    function scheduleExport() {
        exportTimer.restart();
    }

    function requestIntegrationExport() {
        requestedExport++;
        scheduleExport();
        return requestedExport;
    }

    function exportPalette() {
        const p = targetPalette;
        if (!p || Wallpaper.previewPath)
            return;
        const payload = JSON.stringify({
            theme_id: activeId,
            theme_name: activeName,
            dark: !p.light,
            base: p.base, mantle: p.mantle,
            surface: p.surface, surface2: p.surface2,
            text: p.text, muted: p.muted, faint: p.faint,
            line: p.line, accent: p.accent,
            accentText: p.accentText, red: p.red,
            pink: p.pink,
            green: p.green, yellow: p.yellow,
            blue: p.blue, mauve: p.mauve,
            peach: p.peach, teal: p.teal,
            m3Background: p.m3Background, m3SurfaceLow: p.m3SurfaceLow,
            m3Surface: p.m3Surface, m3SurfaceHigh: p.m3SurfaceHigh,
            m3OnSurface: p.m3OnSurface, m3OutlineVariant: p.m3OutlineVariant,
            m3Primary: p.m3Primary, m3OnPrimary: p.m3OnPrimary
        });
        if (exportProcess.running) {
            exportQueued = payload !== exportPayload || requestedExport !== runningExport;
            return;
        }
        if (payload === lastExportPayload && requestedExport === completedExport)
            return;
        exportPayload = payload;
        runningExport = requestedExport;
        exportProcess.running = true;
    }

    function findTheme(id) {
        for (let i = 0; i < themes.length; i++) {
            if (themes[i].id === id)
                return themes[i];
        }
        return null;
    }

    function loadThemes(raw) {
        let parsed = [];
        try {
            parsed = JSON.parse(raw);
        } catch (error) {
            parsed = [];
        }
        if (!Array.isArray(parsed) || parsed.length === 0)
            parsed = [fallbackTheme()];

        // Legacy ids from the first Lunara build.
        const legacy = {
            mocha: "catppuccin-mocha-mint",
            macchiato: "catppuccin-macchiato",
            frappe: "catppuccin-frappe",
            latte: "catppuccin-latte"
        };
        let wanted = Config.theme || "catppuccin-mocha-mint";
        if (legacy[wanted])
            wanted = legacy[wanted];

        themes = parsed;
        loading = false;

        let theme = findTheme(wanted);
        if (!theme) {
            wanted = "catppuccin-mocha-mint";
            theme = findTheme(wanted);
        }
        if (!theme)
            theme = parsed[0];
        selectTheme(theme.id);
    }

    function rescan() {
        if (listProcess.running)
            return;
        listProcess.running = true;
    }

    function selectTheme(id) {
        const theme = findTheme(id);
        if (!theme) {
            rescan();
            return;
        }
        if (theme.matugen === true) {
            isMatugen = true;
            activeId = "matugen";
            activeName = theme.name || "Matugen";
            if (!applyCache())
                applyTheme(theme);
            // A cache may belong to an older wallpaper or normalizer.
            if (Wallpaper.paletteSelection !== "")
                regenerate();
            return;
        }
        applyTheme(theme);
    }

    function nextTheme() {
        const choices = selectableThemes;
        if (choices.length === 0)
            return;
        const next = choices[(choices.findIndex(theme => theme.id === activeId) + 1) % choices.length];
        Config.setTheme(next.id);
        selectTheme(next.id);
    }

    function preview(theme) {
        if (theme && theme.matugen === true) {
            // Preview the generated matugen palette, not the live theme. If
            // no palette has been generated yet, fall back to the theme file's
            // declared colours rather than the current theme's.
            return resolve(root.matugenPreview || theme);
        }
        const palette = resolve(theme);
        return palette;
    }

    function applyCache() {
        if (!cacheFile.loaded)
            return false;
        try {
            const parsed = JSON.parse(cacheFile.text());
            if (!parsed || !parsed.colors)
                return false;
            root.matugenPreview = parsed;
            if (cachedWallpaper && cachedWallpaper !== Wallpaper.palettePath)
                return false;
            if (cachedWallpaper && cachedWallpaper === Wallpaper.revealJob.path
                    && Wallpaper.revealProgress < 1) {
                if (Wallpaper.revealRunning || Wallpaper.spatialPalette) {
                    lateWallpaperPalette = parsed;
                } else {
                    queuedWallpaperPalette = parsed;
                    Wallpaper.palettePrepared(cachedWallpaper);
                }
            } else {
                applyTheme(parsed);
            }
            isMatugen = true;
            activeId = "matugen";
            activeName = "Matugen";
            return true;
        } catch (error) {
            return false;
        }
    }

    function regenerate() {
        const source = Wallpaper.palettePath;
        if (source === "") {
            const path = Wallpaper.paletteSelection;
            if (Wallpaper.isVideo(path)) {
                wallpaperPaletteRequested = true;
                Wallpaper.requestPoster(path, true);
                matugenStatus = Wallpaper.posters[path] === ""
                    ? "This video has no readable poster frame." : "Waiting for the wallpaper poster…";
            }
            return;
        }
        wallpaperPaletteRequested = false;
        if (genProcess.running) {
            generationQueued = generationWallpaper !== source
                || generationMode !== Config.matugenMode;
            return;
        }
        generationWallpaper = source;
        generationMode = Config.matugenMode;
        matugenStatus = "Generating from current wallpaper…";
        genProcess.running = true;
    }

    Component.onCompleted: {
        mkdirProcess.running = true;
        rescan();
    }

    Connections {
        target: Config
        function onThemeChanged() {
            if (root.loading)
                return;
            const wanted = Config.theme;
            if (wanted !== root.activeId)
                root.selectTheme(wanted);
        }
        function onIntegrateHyprlandChanged() {
            root.requestIntegrationExport();
        }
        function onAccentOverrideChanged() {
            if (root.isMatugen)
                root.applyCache();
            else
                root.selectTheme(Config.theme);
        }
        function onMatugenModeChanged() {
            // Regenerate even while another theme is active, so the Matugen
            // preview matches the mode before the user selects it.
            root.regenerate();
        }
    }

    Connections {
        target: Wallpaper
        function onRevealJobChanged() {
            root.queuedWallpaperPalette = null;
            root.lateWallpaperPalette = null;
        }
        function onRevealProgressChanged() {
            if (Wallpaper.revealProgress >= 1 && root.lateWallpaperPalette) {
                const palette = root.lateWallpaperPalette;
                root.lateWallpaperPalette = null;
                if (root.isMatugen && root.cachedWallpaper === Wallpaper.palettePath)
                    root.applyTheme(palette);
            }
        }
        function onRevealStarting(path) {
            if (root.queuedWallpaperPalette && root.cachedWallpaper === path && root.isMatugen) {
                const palette = root.queuedWallpaperPalette;
                root.queuedWallpaperPalette = null;
                Wallpaper.spatialPalette = true;
                root.applyTheme(palette);
            }
        }
        function onPreviewPathChanged() {
            if (!Wallpaper.previewPath)
                root.scheduleExport();
        }
        function onPalettePathChanged() {
            if (root.isMatugen || root.wallpaperPaletteRequested)
                root.regenerate();
        }
        function onPostersChanged() {
            const path = Wallpaper.paletteSelection;
            if (root.wallpaperPaletteRequested && Wallpaper.posters[path] === "")
                root.regenerate();
        }
    }

    Process {
        id: mkdirProcess
        command: ["mkdir", "-p", Config.configDir + "/user-themes", Config.cacheDir, Config.stateDir]
    }

    Process {
        id: listProcess
        command: ["python3", Quickshell.shellPath("scripts/list-themes.py")]
        stdout: StdioCollector {
            onStreamFinished: root.loadThemes(text)
        }
        onExited: (code) => {
            if (code !== 0 && root.loading) {
                root.themes = [root.fallbackTheme()];
                root.loading = false;
                root.applyTheme(root.fallbackTheme());
            }
        }
    }

    Process {
        id: genProcess
        command: [
            "bash", "-lc",
            "set -o pipefail; mkdir -p -- \"$5\" || exit; "
                + "command -v matugen >/dev/null || exit 127; "
                + "timeout --kill-after=1s 5s matugen image \"$1\" --mode \"$4\" --type scheme-tonal-spot "
                + "--source-color-index 0 --fallback-color \"#808080\" --json hex --dry-run "
                + "| python3 \"$2\" \"$4\" > \"$3.tmp\" && mv \"$3.tmp\" \"$3\"",
            "_", root.generationWallpaper, root.normalizer, root.cachePath, root.generationMode, Config.cacheDir
        ]
        onExited: (code) => {
            if (root.generationQueued || root.generationWallpaper !== Wallpaper.palettePath
                    || root.generationMode !== Config.matugenMode) {
                root.generationQueued = true;
                Qt.callLater(() => {
                    root.generationQueued = false;
                    root.regenerate();
                });
                return;
            }
            if (code === 0) {
                root.matugenAvailable = true;
                root.matugenStatus = "Palette updated from current wallpaper.";
                root.cachedWallpaper = root.generationWallpaper;
                cacheFile.reload();
            } else {
                root.matugenAvailable = false;
                Wallpaper.palettePrepared(root.generationWallpaper);
                root.matugenStatus = "Matugen failed (exit " + code + "). Check matugen and the wallpaper path.";
                // Keep the last usable palette and preserve the selected theme.
            }
        }
    }

    Timer {
        id: exportTimer
        interval: 450
        repeat: false
        onTriggered: root.exportPalette()
    }

    Process {
        id: exportProcess
        command: ["python3", root.exporter, "--palette-json", root.exportPayload]
        stderr: StdioCollector { id: exportDiagnostics }
        onExited: (code) => {
            root.exportError = code === 0 ? "" : exportDiagnostics.text.trim();
            if (code === 0)
                root.lastExportPayload = root.exportPayload;
            else
                console.warn("Lunara app theme export failed with exit " + code);
            root.completedExport = root.runningExport;
            root.exportFinished(code, root.completedExport);
            if (root.exportQueued || root.requestedExport !== root.completedExport) {
                root.exportQueued = false;
                Qt.callLater(root.exportPalette);
            }
        }
    }

    FileView {
        id: cacheFile
        path: root.cachePath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: {
            if (root.cachedWallpaper)
                Wallpaper.palettePrepared(root.cachedWallpaper);
        }
        onLoaded: {
            // Always keep the generated palette available for previews, even
            // when matugen is not the active theme.
            try {
                const parsed = JSON.parse(text());
                if (parsed && parsed.colors)
                    root.matugenPreview = parsed;
            } catch (error) {}
            if (root.isMatugen && !genProcess.running && !root.generationQueued)
                root.applyCache();
        }
    }
}
