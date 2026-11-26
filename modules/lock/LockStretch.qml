import "../.."
import QtQuick

TrackedStretch {
    property real rise: 0

    offset: Qt.point(0, rise)
    samplePosition: Motion.cornerPosition(subject.x, subject.y + rise,
        subject.width, subject.height, subject.scale, subject.rotation)
    amount: Motion.panelStretch
    fullSpeed: Motion.controlStretchSpeed / 4
}
