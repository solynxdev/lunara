import "../.."
import QtQuick

ShaderEffect {
    id: root

    required property var controller
    property var source
    readonly property var revealMask: controller?.masking ? controller.maskItem : null
    readonly property var outgoingImage: controller?.outgoingImage ?? null
    readonly property var incomingImage: controller?.incomingImage ?? null
    readonly property real referencesReady: controller?.referencesReady ? 1 : 0
    readonly property real crossfade: controller?.masking ? -1 : Wallpaper.revealProgress
    readonly property var previous: controller?.previousPalette
    readonly property var incoming: Theme.targetPalette
    readonly property var roleGroups: [
        ["m3Primary", "m3OnPrimary", "m3PrimaryContainer", "m3OnPrimaryContainer"],
        ["m3Secondary", "m3OnSecondary", "m3SecondaryContainer", "m3OnSecondaryContainer"],
        ["m3Tertiary", "m3OnTertiary", "m3TertiaryContainer", "m3OnTertiaryContainer"],
        ["m3Surface", "m3SurfaceLow", "m3SurfaceHigh", "m3SurfaceHighest"],
        ["m3SurfaceLowest", "m3Background", "m3OnSurface", "m3OnSurfaceVariant"],
        ["m3InverseSurface", "m3Outline", "m3OutlineVariant", "m3Error"],
        ["m3SurfaceBright", "m3ErrorContainer", "m3OnErrorContainer", "m3OnError"],
        ["lighter135", "lighter115", "darker115", "lighter159"],
        ["tintedText", "lighterSurface104", "lighterSurface110", "lighterSurface112"]
    ]

    function roleColor(values, role) {
        if (!values)
            return Qt.rgba(0, 0, 0, 0);
        switch (role) {
        case "lighter135": return Qt.lighter(values.m3Primary, 1.35);
        case "lighter115": return Qt.lighter(values.m3Primary, 1.15);
        case "darker115": return Qt.darker(values.m3Primary, 1.15);
        case "lighter159": return Qt.lighter(Qt.lighter(values.m3Primary, 1.35), 1.18);
        case "tintedText": return Qt.tint(values.m3OnSurface, Qt.alpha(values.m3Primary, 0.14));
        case "lighterSurface104": return Qt.lighter(values.m3SurfaceHigh, 1.04);
        case "lighterSurface110": return Qt.lighter(values.m3SurfaceHigh, 1.10);
        case "lighterSurface112": return Qt.lighter(values.m3SurfaceHigh, 1.12);
        default: return Qt.color(values[role]);
        }
    }

    function pack(values, group) {
        const [a, b, c, d] = roleGroups[group].map(role => roleColor(values, role));
        return Qt.matrix4x4(a.r, b.r, c.r, d.r, a.g, b.g, c.g, d.g, a.b, b.b, c.b, d.b, 0, 0, 0, 0);
    }

    readonly property matrix4x4 before0: pack(previous, 0)
    readonly property matrix4x4 before1: pack(previous, 1)
    readonly property matrix4x4 before2: pack(previous, 2)
    readonly property matrix4x4 before3: pack(previous, 3)
    readonly property matrix4x4 before4: pack(previous, 4)
    readonly property matrix4x4 before5: pack(previous, 5)
    readonly property matrix4x4 before6: pack(previous, 6)
    readonly property matrix4x4 before7: pack(previous, 7)
    readonly property matrix4x4 before8: pack(previous, 8)
    readonly property matrix4x4 after0: pack(incoming, 0)
    readonly property matrix4x4 after1: pack(incoming, 1)
    readonly property matrix4x4 after2: pack(incoming, 2)
    readonly property matrix4x4 after3: pack(incoming, 3)
    readonly property matrix4x4 after4: pack(incoming, 4)
    readonly property matrix4x4 after5: pack(incoming, 5)
    readonly property matrix4x4 after6: pack(incoming, 6)
    readonly property matrix4x4 after7: pack(incoming, 7)
    readonly property matrix4x4 after8: pack(incoming, 8)

    fragmentShader: Qt.resolvedUrl("../../assets/shaders/transitions/live_widget_palette.frag.qsb")
}
