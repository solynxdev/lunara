import "../.."
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property string screenName: ""
    property var editor: null
    property string selection: ""
    signal chosen(string id)

    readonly property size frame: SurfaceLayout.dashboardSize(screenName, editor?.draft)
    readonly property size reference: SurfaceLayout.size("dashboard")
    readonly property real preferredWidth: frame.width
    readonly property real preferredHeight: frame.height

    RowLayout {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.gap
        height: Theme.controlHeight

        Item { Layout.fillWidth: true }
        CanvasButton {
            text: "Edit layout"
            enabled: !root.editor
            onClicked: Ui.openEditor("dashboard", root.screenName, "objects")
        }
        CanvasButton {
            text: "Close"
            enabled: !root.editor
            onClicked: Ui.closeDashboard()
        }
    }

    Item {
        id: body
        anchors.top: header.bottom
        anchors.topMargin: Theme.gap
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Theme.spaceMedium
        anchors.rightMargin: Theme.spaceMedium
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.gap

        WidgetCanvas {
            anchors.centerIn: parent
            readonly property real contentFit: Math.max(0, Math.min(body.width / root.reference.width,
                body.height / root.reference.height))
            width: root.reference.width * contentFit
            height: root.reference.height * contentFit
            scene: "dashboard"
            interactive: root.enabled && !root.editor
            editing: !!root.editor
            editor: root.editor
            screenName: root.screenName
            selection: root.selection
            onChosen: id => root.chosen(id)
        }
    }
}
