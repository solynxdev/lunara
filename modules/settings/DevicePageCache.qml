import "../.."
import QtQuick

Loader {
    id: cache

    required property Item parking
    property Item host: null
    property bool animateIdle: true
    property bool prewarm: false
    property bool requested: false
    property size initialSize: Qt.size(0, 0)

    parent: host ?? parking
    active: requested
    width: initialSize.width
    height: initialSize.height
    opacity: host ? 1 : 0
    enabled: host !== null
    asynchronous: true
    sourceComponent: DeviceSettings { animateIdle: cache.host !== null && cache.animateIdle }

    onHostChanged: if (host) requested = true

    Timer {
        running: cache.prewarm && !cache.requested
        interval: 700
        onTriggered: cache.requested = true
    }

    Connections {
        target: cache.item

        function onLogoChanged() {
            if (!cache.host && cache.prewarm && cache.item.logo)
                Qt.callLater(cache.warmArtwork);
        }
    }

    function warmArtwork() {
        if (!host && item?.logo)
            item.grabToImage(() => {}, Qt.size(320, 220));
    }

    Binding on width {
        when: cache.host !== null
        value: cache.host?.width ?? 0
        restoreMode: Binding.RestoreNone
    }

    Binding on height {
        when: cache.host !== null
        value: cache.host?.height ?? 0
        restoreMode: Binding.RestoreNone
    }
}
