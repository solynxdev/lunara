pragma Singleton
import Quickshell
import QtQuick
import "../.." as Lunara

Singleton {
    readonly property var wallpaperRoles: Lunara.Wallpaper.spatialPalette ? Lunara.Theme.targetPalette : null

    function role(name) {
        return wallpaperRoles?.[name] ?? Lunara.Theme[name];
    }

    readonly property string fontFamily: Lunara.Theme.font
    readonly property string iconFont: Lunara.Theme.iconFont
    readonly property color text: role("m3OnSurface")
    readonly property color onSurface: text
    readonly property color primary: role("m3Primary")
    readonly property color mauve: primary
    readonly property color blue: primary
    readonly property color sapphire: role("m3PrimaryContainer")
    readonly property color peach: role("m3Tertiary")
    readonly property color pink: role("m3TertiaryContainer")
    readonly property color green: role("m3Secondary")
    readonly property color teal: green
    readonly property color yellow: role("m3SecondaryContainer")
    readonly property color red: role("m3Error")
    readonly property color surface0: role("m3Surface")
    readonly property color surface1: role("m3SurfaceHigh")
    readonly property color surface2: role("m3SurfaceHighest")
    readonly property color mantle: role("m3SurfaceLow")
    readonly property color crust: role("m3Background")
    readonly property color base: role("m3SurfaceLowest")
    readonly property color overlay0: role("m3InverseSurface")
    readonly property color overlay1: overlay0
    readonly property color overlay2: overlay0
    readonly property color subtext0: role("m3OnSurfaceVariant")
    readonly property color subtext1: role("m3Outline")
    readonly property real borderRadius: Lunara.Theme.radiusCard
    readonly property real clampedBorderRadius: borderRadius
    readonly property real elementOpacity: Lunara.Theme.glassShell.a
    readonly property bool liquidGlass: false
    readonly property var availableFontPaths: ({})
    readonly property var matugenColors: ({
        primary: String(primary),
        primary_container: String(sapphire),
        secondary: String(green),
        tertiary: String(peach),
        on_primary_container: String(role("m3OnPrimaryContainer"))
    })
}
