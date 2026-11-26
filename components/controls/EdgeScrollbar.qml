import "../.."
import QtQuick
import QtQuick.Controls as Controls

Controls.ScrollBar {
    id: root

    policy: Controls.ScrollBar.AsNeeded
    hoverEnabled: true
    padding: 2
    implicitWidth: Theme.spaceSmall
    minimumSize: 0.07
    Accessible.name: "Scroll position"

    contentItem: Rectangle {
        id: thumb
        implicitWidth: Theme.spaceXSmall
        radius: width / 2
        color: root.pressed ? Theme.m3Primary : Theme.m3Outline
        opacity: root.size < 1 && (root.active || root.hovered || root.pressed) ? 1 : 0
        transform: TrackedStretch {
            subject: thumb
            fullSpeed: Motion.controlStretchSpeed / 2
        }
        Behavior on opacity {
            NumberAnimation { duration: Motion.slow; easing.type: Motion.easeOut }
        }
    }
}
