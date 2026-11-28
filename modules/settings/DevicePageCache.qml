import "../.."
import QtQuick

Loader {
    id: cache

    required property Item parking
    property Item host: null
    property bool animateIdle: true
    property bool requested: false

    parent: host ?? parking
    active: requested
    visible: host !== null
    enabled: visible
    asynchronous: true
    sourceComponent: DeviceSettings { animateIdle: cache.animateIdle }

    onHostChanged: if (host) requested = true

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
