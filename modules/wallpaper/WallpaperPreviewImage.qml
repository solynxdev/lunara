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

    ShaderEffect {
        id: mask
        anchors.fill: parent
        visible: false
        layer.enabled: preview.maskTransition

        property vector2d localSize: Qt.vector2d(width, height)
        property vector2d itemSize: preview.desktopBounds.width > 0
            ? Qt.vector2d(preview.desktopBounds.width, preview.desktopBounds.height) : localSize
        property vector2d outputOffset: preview.desktopBounds.width > 0
            ? Qt.vector2d(preview.desktopOrigin.x - preview.desktopBounds.x, preview.desktopOrigin.y - preview.desktopBounds.y)
            : Qt.vector2d(0, 0)
        property real progress: preview.reveal
        property real transitionType: preview.transition
        property vector2d origin: preview.transition === 7 ? Qt.vector2d(0.5, 0.5)
            : Qt.vector2d(0.25 + (preview.seed % 50) / 100, 0.3 + (preview.seed % 40) / 100)
        property vector4d params: Qt.vector4d(preview.transition === 8 ? 80 : Math.floor(preview.seed) % 2,
            Math.floor(preview.seed) % 8, preview.seed, 0)
        property color tint: "transparent"

        fragmentShader: Qt.resolvedUrl("../../assets/shaders/transitions/"
            + (preview.transition < 10 ? "wallpaper_transition.frag.qsb" : "lunara_transition.frag.qsb"))
    }

    Loader {
        anchors.fill: parent
        active: preview.maskTransition && (preview.transition === 4 || preview.transition === 9)
        sourceComponent: ShaderEffect {
            property vector2d itemSize: mask.itemSize
            property vector2d localSize: mask.localSize
            property vector2d outputOffset: mask.outputOffset
            property real progress: mask.progress
            property real transitionType: mask.transitionType
            property vector2d origin: mask.origin
            property vector4d params: Qt.vector4d(mask.params.x, mask.params.y, mask.params.z, 1)
            property color tint: Theme.m3Primary
            fragmentShader: mask.fragmentShader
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
