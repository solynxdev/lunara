import "../.."
import QtQuick
import QtQuick.Layouts

GlassCard {
    default property alias controls: contents.data
    implicitHeight: contents.implicitHeight + 2 * Theme.spaceMedium

    ColumnLayout {
        id: contents
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: Theme.spaceMedium
        spacing: Theme.gap
    }
}
