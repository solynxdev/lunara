import "../.."
import QtQuick

Item {
    id: root

    required property string path
    property bool enabledForVideo: true
    property bool mayPlay: true
    property bool loop: false
    readonly property bool failed: backend.status === Loader.Error || (backend.item?.failed ?? false)
    readonly property bool showingVideo: backend.item?.showingVideo ?? false

    Loader {
        id: backend
        anchors.fill: parent
        active: root.enabledForVideo && Wallpaper.isVideo(root.path) && !Wallpaper.videoBackendMissing
        source: Qt.resolvedUrl("WallpaperVideo.qml")
        asynchronous: true
        onStatusChanged: {
            if (status === Loader.Error)
                Wallpaper.videoBackendMissing = true;
        }
    }

    Binding { target: backend.item; property: "path"; value: root.path; when: !!backend.item }
    Binding { target: backend.item; property: "mayPlay"; value: root.mayPlay; when: !!backend.item }
    Binding { target: backend.item; property: "loop"; value: root.loop; when: !!backend.item }
}
