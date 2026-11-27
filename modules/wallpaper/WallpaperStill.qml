import "../.."
import QtQuick

Item {
    id: root

    property string imageUrl: ""
    property bool keepOnEmpty: false
    property bool instantFirstImage: false
    property bool shareDecode: false
    property int duration: Motion.wallpaper
    property var pool: Wallpaper.transitionPool
    property var job: null
    property string output: ""
    property point desktopOrigin: Qt.point(0, 0)
    property bool reducedMotion: Config.wallpaperReducedMotion
    property int front: -1
    readonly property var frontImage: front === 0 ? first : front === 1 ? second : null
    readonly property bool hasFrame: frontImage !== null && frontImage.reveal > 0
    readonly property bool settled: frontImage?.source.toString() === imageUrl && frontImage.reveal >= 1
    readonly property bool failed: (first.source.toString() === imageUrl && first.status === Image.Error)
        || (second.source.toString() === imageUrl && second.status === Image.Error)

    function load() {
        if (!imageUrl) {
            if (!keepOnEmpty) {
                front = -1;
                first.source = "";
                second.source = "";
            }
            return;
        }
        const superseded = frontImage?.syncJob && frontImage.syncJob !== job && job?.previousProgress === 0;
        if (superseded)
            front = 1 - front;

        const current = frontImage;
        const incoming = front === 0 ? second : first;
        if (current && current.source.toString() === imageUrl) {
            if (superseded) {
                incoming.resetReveal();
                incoming.source = "";
            }
            if (job)
                Wallpaper.readyToReveal(job, output);
            return;
        }
        incoming.resetReveal();
        incoming.source = imageUrl;
        if (incoming.status === Image.Ready)
            present(incoming);
    }

    function present(image) {
        if (image.source.toString() !== imageUrl || (front === 0 ? first : front === 1 ? second : null) === image)
            return;
        const selection = job ? job.index : Wallpaper.pickTransition(pool);
        image.transition = front < 0 || reducedMotion || GraphicsInfo.api === GraphicsInfo.Software
            ? 0 : Math.max(0, selection);
        image.seed = job ? job.seed : Math.random() * 100;
        const firstImage = front < 0;
        image.fadeDuration = reducedMotion ? Motion.fast
            : image.transition > 0 ? Wallpaper.transitions[image.transition][2] : duration;
        if (front >= 0)
            (front === 0 ? first : second).hold();
        front = image === first ? 0 : 1;
        if (job)
            Wallpaper.readyToReveal(job, output);
        if (job && !firstImage && Wallpaper.revealProgress < 1) {
            image.syncJob = job;
        } else if (job || selection < 0 || (firstImage && instantFirstImage)) {
            image.hold();
            releasePrevious(image, image === first ? second : first);
        } else {
            image.fade();
        }
    }

    function releasePrevious(image, previous) {
        if (image.source.toString() === imageUrl && previous.source.toString() !== imageUrl)
            previous.source = "";
    }

    onImageUrlChanged: load()
    onJobChanged: load()
    onKeepOnEmptyChanged: if (!imageUrl) load()

    WallpaperPreviewImage {
        id: first
        anchors.fill: parent
        desktopOrigin: root.desktopOrigin
        cache: root.shareDecode
        z: root.front === 0 ? 1 : 0
        onReady: root.present(first)
        onSettled: root.releasePrevious(first, second)
    }
    WallpaperPreviewImage {
        id: second
        anchors.fill: parent
        desktopOrigin: root.desktopOrigin
        cache: root.shareDecode
        z: root.front === 1 ? 1 : 0
        onReady: root.present(second)
        onSettled: root.releasePrevious(second, first)
    }
}
