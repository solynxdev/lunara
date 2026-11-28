import "../.."
import QtQuick
import QtQuick.Effects

Item {
    id: root

    required property Item subject
    required property point position
    property real angle: 0
    property rect desktop: Wallpaper.desktopBounds
    property var snapshot: null
    property var job: null
    property var previousPalette: null
    readonly property bool live: Config.liveWidgetPalette
    readonly property bool liveReveal: live && previousPalette !== null && Theme.targetPalette !== previousPalette
        && Wallpaper.spatialPalette && job === Wallpaper.revealJob && Wallpaper.revealProgress < 1
    readonly property alias maskItem: mask
    readonly property bool fading: !live && Wallpaper.spatialPalette && job === Wallpaper.revealJob
        && Wallpaper.revealProgress < 1 && snapshot !== null && oldWidgets.status === Image.Ready
    readonly property bool masking: (liveReveal || fading) && job.index > 0

    Connections {
        target: Wallpaper

        function onRevealJobChanged() {
            root.snapshot = null;
            const next = Wallpaper.revealJob;
            root.job = next;
            root.previousPalette = root.live && next.index >= 0 ? Theme.targetPalette : null;
            if (root.live || Config.theme !== "matugen" || Wallpaper.revealProgress !== 0 || next.index < 0
                    || root.subject.width < 1 || root.subject.height < 1)
                return;
            const scale = Math.min(1, 2560 / Math.max(root.subject.width, root.subject.height));
            root.subject.grabToImage(result => {
                if (root.job === next && !root.live && Wallpaper.revealProgress < 1)
                    root.snapshot = result;
            }, Qt.size(Math.ceil(root.subject.width * scale), Math.ceil(root.subject.height * scale)));
        }

        function onRevealProgressChanged() {
            if (Wallpaper.revealProgress >= 1) {
                root.snapshot = null;
                root.previousPalette = null;
            }
        }
    }

    Image {
        id: oldWidgets
        anchors.fill: parent
        source: root.snapshot ? root.snapshot.url : ""
        visible: root.fading
        opacity: root.masking ? 1 : 1 - Wallpaper.revealProgress
        cache: false
        layer.enabled: root.masking
        layer.effect: MultiEffect {
            maskEnabled: true
            maskInverted: true
            maskSource: mask
            autoPaddingEnabled: false
        }
    }

    WallpaperRevealMask {
        id: mask
        anchors.fill: parent
        visible: false
        layer.enabled: root.masking
        desktop: root.desktop
        position: root.position
        angle: root.angle
        job: root.job
        transitionType: root.job?.index ?? 0
        seed: root.job?.seed ?? 0
        progress: Wallpaper.revealProgress
    }
}
