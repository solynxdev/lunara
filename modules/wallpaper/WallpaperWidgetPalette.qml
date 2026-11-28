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
    property var incomingSnapshot: null
    property var job: null
    property var previousPalette: null
    readonly property bool live: Config.liveWidgetPalette
    readonly property bool liveReveal: live && previousPalette !== null && Theme.targetPalette !== previousPalette
        && Wallpaper.spatialPalette && job === Wallpaper.revealJob && Wallpaper.revealProgress < 1
    readonly property alias maskItem: mask
    readonly property alias outgoingImage: oldWidgets
    readonly property alias incomingImage: newWidgets
    readonly property bool referencesReady: liveReveal && oldWidgets.status === Image.Ready
        && newWidgets.status === Image.Ready
    readonly property bool fading: !live && Wallpaper.spatialPalette && job === Wallpaper.revealJob
        && Wallpaper.revealProgress < 1 && snapshot !== null && oldWidgets.status === Image.Ready
    readonly property bool masking: (liveReveal || fading) && job.index > 0

    function capture(jobToCapture, receive) {
        if (subject.width < 1 || subject.height < 1)
            return;
        const scale = Math.min(1, 2560 / Math.max(subject.width, subject.height));
        subject.grabToImage(result => {
            if (root.job === jobToCapture && Wallpaper.revealProgress < 1)
                receive(result);
        }, Qt.size(Math.ceil(subject.width * scale), Math.ceil(subject.height * scale)));
    }

    Connections {
        target: Wallpaper

        function onRevealJobChanged() {
            root.snapshot = null;
            root.incomingSnapshot = null;
            const next = Wallpaper.revealJob;
            root.job = next;
            root.previousPalette = root.live && next.index >= 0 ? Theme.targetPalette : null;
            if (Config.theme !== "matugen" || Wallpaper.revealProgress !== 0 || next.index < 0)
                return;
            root.capture(next, result => {
                if (!root.live || !Wallpaper.spatialPalette)
                    root.snapshot = result;
            });
        }

        function onRevealStarting() {
            if (!root.live || !root.snapshot)
                return;
            const next = root.job;
            Qt.callLater(() => {
                if (next === root.job && root.liveReveal)
                    root.capture(next, result => root.incomingSnapshot = result);
            });
        }

        function onRevealProgressChanged() {
            if (Wallpaper.revealProgress >= 1) {
                root.snapshot = null;
                root.incomingSnapshot = null;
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

    Image {
        id: newWidgets
        anchors.fill: parent
        source: root.incomingSnapshot ? root.incomingSnapshot.url : ""
        visible: false
        cache: false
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
