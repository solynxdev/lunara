import QtQuick
import "../.."

// Label + optional description on the left, arbitrary control on the right.
// Every settings page uses this so spacing and hit areas stay identical.
Item {
    id: root

    property string title: ""
    property string description: ""
    property bool stacked: false
    property int contentWidth: 190

    default property alias content: host.data

    implicitWidth: parent ? parent.width : 300
    implicitHeight: stacked
        ? labelColumn.implicitHeight + host.implicitHeight + 10
        : Math.max(Theme.controlHeight, Math.max(labelColumn.implicitHeight, host.implicitHeight) + 2 * Theme.gap)

    Column {
        id: labelColumn
        anchors {
            left: parent.left
            right: root.stacked ? parent.right : host.left
            rightMargin: root.stacked ? 0 : Theme.spaceMedium
            top: parent.top
            topMargin: root.description === "" && !root.stacked
                ? Math.max(0, (parent.height - labelColumn.implicitHeight) / 2)
                : Theme.gap
        }
        spacing: root.description === "" ? 0 : 2

        Text {
            width: parent.width
            text: root.title
            color: Theme.m3OnSurface
            font.family: Theme.font
            font.pixelSize: Theme.bodySize
            font.weight: Theme.weightMedium
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            visible: text !== ""
            text: root.description
            color: Theme.m3OnSurfaceVariant
            font.family: Theme.font
            font.pixelSize: Theme.labelSize
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
    }

    Item {
        id: host
        readonly property string controlLabel: root.title
        anchors {
            right: parent.right
            top: root.stacked ? labelColumn.bottom : parent.top
            topMargin: root.stacked ? 8 : 0
        }
        width: root.stacked ? parent.width : root.contentWidth
        // In the regular one-line layout, children are vertically centred in
        // the host. Measuring childrenRect there feeds the row height back
        // into the children's y positions and creates an implicitHeight loop.
        implicitHeight: root.stacked ? childrenRect.height : 0
        height: root.stacked ? implicitHeight : parent.height
    }
}
