import "../.."
import QtQuick
import QtQuick.Effects
import QtQuick.Window

Image {
    id: preview
    property real localReveal: 0
    property var syncJob: null
    property point desktopOrigin: Qt.point(0, 0)
    readonly property rect desktopBounds: syncJob ? Wallpaper.desktopBounds : Qt.rect(0, 0, 0, 0)
    readonly property real reveal: syncJob
        ? (syncJob === Wallpaper.revealJob ? Wallpaper.revealProgress : 1) : localReveal
    property int fadeDuration: Motion.slower
    property int transition: 0
    property real seed: 0
    readonly property bool maskTransition: transition > 0 && reveal > 0 && reveal < 1
    signal ready()
    signal settled()

    readonly property int decodeLimit: Math.min(7680,
        Math.ceil(Math.max(width, height, 1) * Math.max(1, Screen.devicePixelRatio) * 1.125))

    opacity: maskTransition ? 1 : reveal
    asynchronous: true
    cache: false
    sourceSize: Qt.size(decodeLimit, decodeLimit)
    fillMode: Image.PreserveAspectCrop
    smooth: true
    mipmap: true
    layer.enabled: maskTransition
    layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: mask
        autoPaddingEnabled: false
    }

    WallpaperRevealMask {
        id: mask
        anchors.fill: parent
        visible: false
        layer.enabled: preview.maskTransition
        desktop: preview.desktopBounds
        position: preview.desktopOrigin
        job: preview.syncJob
        progress: preview.reveal
        transitionType: preview.transition
        seed: preview.seed
    }

    Loader {
        anchors.fill: parent
        active: preview.maskTransition && (preview.transition === 4 || preview.transition === 9)
        sourceComponent: WallpaperRevealMask {
            desktop: mask.desktop
            position: mask.position
            job: mask.job
            progress: mask.progress
            transitionType: mask.transitionType
            seed: mask.seed
            overlay: true
        }
    }
    onStatusChanged: {
        if (status === Image.Ready)
            preview.ready();
    }

    function fade() { fadeIn.restart(); }
    function hold() {
        fadeIn.stop();
        localReveal = 1;
        syncJob = null;
    }
    function resetReveal() {
        fadeIn.stop();
        syncJob = null;
        localReveal = 0;
    }
    onRevealChanged: {
        if (!syncJob || reveal < 1)
            return;
        const completed = syncJob;
        Qt.callLater(() => {
            if (syncJob === completed && reveal >= 1) {
                hold();
                settled();
            }
        });
    }

    NumberAnimation {
        id: fadeIn
        target: preview
        property: "localReveal"
        from: 0
        to: 1
        duration: preview.fadeDuration
        easing.type: preview.transition > 0 ? Easing.InOutCubic : Motion.easeOut
        onFinished: preview.settled()
    }
}
