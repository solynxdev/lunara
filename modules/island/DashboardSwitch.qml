import "../.."
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

Item {
    id: root

    required property string label
    required property string glyph
    required property bool checked
    property string detail: ""
    property string status: checked ? "On" : "Off"
    signal toggled()
    signal openDetails()

    implicitHeight: Theme.controlHeight + 12

    RowLayout {
        anchors.fill: parent
        spacing: Theme.gap

        Controls.Button {
            id: toggle
            readonly property real diameter: Math.min(root.height, 48, Math.max(26, root.width * 0.34))
            Layout.preferredWidth: diameter
            Layout.preferredHeight: diameter
            Layout.alignment: Qt.AlignVCenter
            padding: 0
            checkable: true
            checked: root.checked
            Accessible.name: root.label
            onClicked: root.toggled()
            HoverHandler { cursorShape: Qt.PointingHandCursor }

            background: Rectangle {
                radius: toggle.down ? Theme.radiusSm : root.checked ? height / 2 : Theme.radiusCard
                color: root.checked ? Theme.m3Primary : Qt.alpha(Theme.m3SurfaceHighest, 0.72)
                scale: toggle.down ? 0.94 : 1
                border.width: toggle.visualFocus ? 2 : 0
                border.color: root.checked ? Theme.m3OnPrimary : Theme.m3Primary
                Behavior on radius { NumberAnimation { duration: Motion.normal; easing.type: Motion.easeOut } }
                Behavior on color { ColorAnimation { duration: Motion.fast } }
                Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.easeOut } }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: root.checked ? Theme.m3OnPrimary : Theme.m3OnSurface
                    opacity: toggle.down || toggle.visualFocus ? 0.12 : toggle.hovered ? 0.08 : 0
                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                }
            }

            contentItem: Item {
                Text {
                    id: icon
                    anchors.centerIn: parent
                    text: root.glyph
                    color: root.checked ? Theme.m3OnPrimary : Theme.m3OnSurface
                    font.family: Theme.iconFont
                    font.pixelSize: Math.round(toggle.diameter * 0.4)
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    transform: Translate {
                        x: icon.width / 2 - glyphBounds.tightBoundingRect.x - glyphBounds.tightBoundingRect.width / 2
                        y: icon.height / 2 - icon.baselineOffset
                            - glyphBounds.tightBoundingRect.y - glyphBounds.tightBoundingRect.height / 2
                    }
                }

                TextMetrics {
                    id: glyphBounds
                    font: icon.font
                    text: icon.text
                }
            }
        }

        Controls.Button {
            id: details
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            leftPadding: Theme.spaceSmall
            rightPadding: Theme.spaceSmall
            Accessible.name: root.detail
            Accessible.description: root.status
            onClicked: root.openDetails()
            HoverHandler { cursorShape: Qt.PointingHandCursor }

            background: Rectangle {
                radius: details.down ? Theme.radiusSm : Theme.radiusCard
                color: root.checked ? Qt.alpha(Theme.m3PrimaryContainer, 0.88)
                    : Qt.alpha(Theme.m3SurfaceHigh, 0.66)
                border.width: details.visualFocus ? 2 : 0
                border.color: Theme.m3Primary
                Behavior on radius { NumberAnimation { duration: Motion.normal; easing.type: Motion.easeOut } }
                Behavior on color { ColorAnimation { duration: Motion.fast } }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: root.checked ? Theme.m3OnPrimaryContainer : Theme.m3OnSurface
                    opacity: details.down || details.visualFocus ? 0.12 : details.hovered ? 0.08 : 0
                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                }
            }

            contentItem: RowLayout {
                spacing: Theme.spaceXSmall

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: root.label
                        color: root.checked ? Theme.m3OnPrimaryContainer : Theme.m3OnSurface
                        font.family: Theme.font
                        font.pixelSize: Theme.labelSize
                        font.weight: Theme.weightSemibold
                        elide: Text.ElideRight
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.status
                        textFormat: Text.PlainText
                        color: root.checked ? Qt.alpha(Theme.m3OnPrimaryContainer, 0.78) : Theme.m3OnSurfaceVariant
                        font.family: Theme.font
                        font.pixelSize: Theme.captionSize
                        elide: Text.ElideRight
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                    }
                }

                Text {
                    visible: details.availableWidth >= 36
                    text: "\uf105"
                    color: root.checked ? Theme.m3OnPrimaryContainer : Theme.m3OnSurfaceVariant
                    font.family: Theme.iconFont
                    font.pixelSize: Theme.labelSize
                }
            }
        }
    }
}
