import "../.."
import QtQuick

Item {
    id: root

    property string imageUrl: ""
    property bool keepOnEmpty: false
    property int duration: Motion.wallpaper
    property string transition: Config.wallpaperTransition
    property bool reducedMotion: Config.wallpaperReducedMotion
    property int front: -1
    readonly property var frontImage: front === 0 ? first : front === 1 ? second : null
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
        const current = front === 0 ? first : front === 1 ? second : null;
        const incoming = front === 0 ? second : first;
        if (current && current.source.toString() === imageUrl)
            return;
        incoming.reveal = 0;
        incoming.source = imageUrl;
        if (incoming.status === Image.Ready)
            present(incoming);
    }

    function present(image) {
        if (image.source.toString() !== imageUrl || (front === 0 ? first : front === 1 ? second : null) === image)
            return;
        image.transition = front < 0 || reducedMotion || GraphicsInfo.api === GraphicsInfo.Software
            ? 0 : Wallpaper.transitionIndex(transition);
        image.seed = Math.random() * 100;
        image.fadeDuration = reducedMotion ? Motion.fast
            : image.transition > 0 ? Wallpaper.transitions[image.transition][2] : duration;
        if (front >= 0)
            (front === 0 ? first : second).hold();
        front = image === first ? 0 : 1;
        image.fade();
    }

    function releasePrevious(image, previous) {
        if (image.source.toString() === imageUrl && previous.source.toString() !== imageUrl)
            previous.source = "";
    }

    onImageUrlChanged: load()
    onKeepOnEmptyChanged: if (!imageUrl) load()

    WallpaperPreviewImage {
        id: first
        anchors.fill: parent
        z: root.front === 0 ? 1 : 0
        onReady: root.present(first)
        onSettled: root.releasePrevious(first, second)
    }
    WallpaperPreviewImage {
        id: second
        anchors.fill: parent
        z: root.front === 1 ? 1 : 0
        onReady: root.present(second)
        onSettled: root.releasePrevious(second, first)
    }
}
