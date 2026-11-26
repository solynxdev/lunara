import Quickshell
import "../.."
import Quickshell.Wayland
import QtQuick

// One lock surface per monitor. WlSessionLock instantiates this component for
// every screen; the view itself is shared so all surfaces show the same state
// and the focused one authenticates.
WlSessionLockSurface {
    id: root

    color: Theme.base

    LockView {
        anchors.fill: parent
        interactive: true
        screenName: root.screen?.name || ""
    }
}
