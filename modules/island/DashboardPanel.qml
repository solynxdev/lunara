import "../.."
import QtQuick
import QtQuick.Layouts

GlassCard {
    id: panel

    default property alias controls: contents.data
    property real verticalPadding: Theme.spaceMedium
    property real rowSpacing: Theme.gap
    implicitHeight: contents.implicitHeight + 2 * verticalPadding

    ColumnLayout {
        id: contents
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: Theme.spaceMedium
        anchors.rightMargin: Theme.spaceMedium
        anchors.topMargin: panel.verticalPadding
        anchors.bottomMargin: panel.verticalPadding
        spacing: panel.rowSpacing
    }
}
