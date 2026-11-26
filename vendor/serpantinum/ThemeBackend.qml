pragma Singleton
import Quickshell
import QtQuick
import "../.." as Lunara

Singleton {
    readonly property var wallpaperRoles: Lunara.Wallpaper.spatialPalette ? Lunara.Theme.targetPalette : null

    readonly property string fontFamily: Lunara.Theme.font
    readonly property color text: wallpaperRoles?.m3OnSurface || Lunara.Theme.m3OnSurface
    readonly property color onSurface: text
    readonly property color primary: Lunara.Theme.m3Primary
    readonly property color mauve: wallpaperRoles?.m3Tertiary || Lunara.Theme.m3Tertiary
    readonly property color surface0: wallpaperRoles?.m3SurfaceHigh || Lunara.Theme.m3SurfaceHigh
    readonly property color surface1: wallpaperRoles?.m3SurfaceHigh || Lunara.Theme.m3SurfaceHigh
    readonly property color surface2: wallpaperRoles?.m3SurfaceHighest || Lunara.Theme.m3SurfaceHighest
    readonly property color mantle: wallpaperRoles?.mantle || Lunara.Theme.mantle
    readonly property color crust: wallpaperRoles?.base || Lunara.Theme.base
    readonly property color base: wallpaperRoles?.base || Lunara.Theme.base
    readonly property color overlay0: wallpaperRoles?.faint || Lunara.Theme.faint
    readonly property color overlay1: wallpaperRoles?.m3Outline || Lunara.Theme.m3Outline
    readonly property color overlay2: wallpaperRoles?.m3OnSurfaceVariant || Lunara.Theme.m3OnSurfaceVariant
    readonly property color subtext0: wallpaperRoles?.m3OnSurfaceVariant || Lunara.Theme.m3OnSurfaceVariant
    readonly property color subtext1: wallpaperRoles?.m3OnSurfaceVariant || Lunara.Theme.m3OnSurfaceVariant
    readonly property color green: Lunara.Theme.green
    readonly property color red: Lunara.Theme.red
    readonly property color blue: Lunara.Theme.blue
    readonly property color teal: Lunara.Theme.teal
    readonly property color yellow: Lunara.Theme.yellow
    readonly property color pink: Lunara.Theme.pink
    readonly property color peach: Lunara.Theme.peach
    readonly property color sapphire: Lunara.Theme.m3Secondary
    readonly property real borderRadius: Lunara.Theme.radiusCard
    readonly property real clampedBorderRadius: borderRadius
    readonly property real elementOpacity: Lunara.Theme.glassShell.a
    readonly property bool liquidGlass: false
    readonly property var matugenColors: ({})
    readonly property var availableFontPaths: ({})
    readonly property string iconFont: Lunara.Theme.iconFont
}
