import Quickshell
import "../.."
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    required property var entry
    required property real layoutWidth
    property bool critical: false
    property int queuedCritical: 0
    property real remaining: 0
    signal dismissed()
    signal invoked(string identifier)

    readonly property var actions: entry ? entry.actions.filter(action => action.identifier !== "default").slice(0, 3) : []
    readonly property real padding: Theme.spaceMedium
    implicitHeight: contents.implicitHeight + 2 * padding
    clip: true

    ColumnLayout {
        id: contents
        x: root.padding
        y: root.padding
        width: Math.max(1, root.layoutWidth - 2 * root.padding)
        spacing: Theme.spaceSmall

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.gap

            Squircle {
                Layout.preferredWidth: Theme.spaceXLarge
                Layout.preferredHeight: Theme.spaceXLarge
                radius: Theme.radiusSm
                color: root.critical ? Theme.m3ErrorContainer : Theme.m3SecondaryContainer

                Image {
                    id: appIcon
                    anchors.fill: parent
                    anchors.margins: Theme.spaceXSmall
                    sourceSize: Qt.size(Theme.spaceXLarge, Theme.spaceXLarge)
                    source: root.entry ? (root.entry.image || (root.entry.appIcon
                        ? Quickshell.iconPath(root.entry.appIcon, true) : "")) : ""
                    visible: status === Image.Ready
                    fillMode: Image.PreserveAspectFit
                }

                Text {
                    anchors.centerIn: parent
                    visible: !appIcon.visible
                    text: root.critical ? "\uf071" : "\uf0f3"
                    font.family: Theme.iconFont
                    font.pixelSize: Theme.labelSize
                    color: root.critical ? Theme.m3OnErrorContainer : Theme.m3OnSecondaryContainer
                }
            }

            Text {
                Layout.fillWidth: true
                text: root.entry ? root.entry.appName || "Notification" : ""
                color: Theme.m3OnSurfaceVariant
                font.family: Theme.font
                font.pixelSize: Theme.labelSize
                font.weight: Theme.weightSemibold
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }

            Text {
                visible: root.critical
                text: root.queuedCritical > 1 ? "Critical · " + root.queuedCritical + " waiting" : "Critical"
                color: Theme.m3Error
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
            }

            CanvasButton {
                implicitHeight: Theme.spaceXLarge
                glyph: "\uf00d"
                quiet: true
                Accessible.name: root.critical ? "Acknowledge critical notification" : "Dismiss banner"
                onClicked: root.dismissed()
            }
        }

        Text {
            Layout.fillWidth: true
            visible: text.length > 0
            text: root.entry ? root.entry.summary : ""
            font.family: Theme.font
            font.pixelSize: Theme.bodySize
            font.weight: Theme.weightSemibold
            color: Theme.m3OnSurface
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        Text {
            Layout.fillWidth: true
            visible: text.length > 0
            text: root.entry ? root.entry.body : ""
            font.family: Theme.font
            font.pixelSize: Theme.bodySize
            color: Theme.m3OnSurfaceVariant
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.actions.length > 0
            spacing: Theme.gap

            Repeater {
                model: root.actions
                delegate: CanvasButton {
                    required property var modelData
                    Layout.maximumWidth: Math.max(1, (contents.width - 2 * Theme.gap) / 3)
                    text: modelData.text
                    onClicked: root.invoked(modelData.identifier)
                }
            }

            Item { Layout.fillWidth: true }
        }
    }

    Rectangle {
        visible: !root.critical
        x: root.padding
        y: parent.height - Theme.spaceSmall
        width: Math.max(0, parent.width - 2 * root.padding)
        height: 2
        radius: height / 2
        color: Theme.glassPanelHover

        Rectangle {
            width: parent.width * root.remaining
            height: parent.height
            radius: parent.radius
            color: Theme.m3Primary
        }
    }
}
