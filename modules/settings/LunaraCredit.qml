pragma ComponentBehavior: Bound
import "../.."
import QtQuick

Item {
    id: root

    required property real phase
    required property bool moving
    readonly property string text: "Version 0.3 · by solynxdev"
    readonly property int separator: text.indexOf("·")
    readonly property real turn: 2 * Math.PI

    implicitWidth: plainText.implicitWidth + 14
    implicitHeight: plainText.implicitHeight
    Accessible.role: Accessible.StaticText
    Accessible.name: text

    Text {
        id: plainText
        anchors.centerIn: parent
        visible: !root.moving
        text: root.text
        textFormat: Text.PlainText
        color: Theme.m3OnSurfaceVariant
        font.family: Theme.font
        font.pixelSize: Theme.labelSize
        Accessible.ignored: true
    }

    Item {
        anchors.centerIn: parent
        width: plainText.implicitWidth
        height: plainText.implicitHeight

        Repeater {
            model: root.moving ? root.text.split("") : []

            delegate: Text {
                id: glyph

                required property int index
                required property string modelData

                readonly property bool version: index < root.separator
                readonly property real groupAngle: root.turn * (root.phase * (version ? 7 : 9)
                    + (version ? 0.2 : 0.64))
                readonly property real angle: root.turn * (root.phase * (12 + index % 7) + (index * 5 % 19) / 19)
                readonly property real lift: Math.sin(groupAngle) * (index === root.separator ? 0.35 : 0.9)

                visible: modelData !== " "
                text: modelData
                textFormat: Text.PlainText
                font: plainText.font
                color: Qt.tint(Qt.darker(Theme.m3OnSurfaceVariant, 1 + 0.038 * (1 - lift)),
                    Qt.alpha(Theme.m3Primary, 0.05 + 0.08 * Math.max(0, lift)))
                x: prefix.advanceWidth - cell.advanceWidth + 0.24 * Math.cos(angle)
                y: -lift + 0.45 * Math.sin(angle)
                Accessible.ignored: true

                TextMetrics {
                    id: prefix
                    font: plainText.font
                    text: root.text.slice(0, glyph.index + 1)
                }

                TextMetrics {
                    id: cell
                    font: plainText.font
                    text: glyph.text
                }
            }
        }

        Repeater {
            model: root.moving ? 2 : 0

            delegate: Rectangle {
                required property int index

                readonly property real angle: root.turn * (root.phase * (index === 0 ? 8 : 11) + 0.28 * index)
                readonly property real twinkle: (1 + Math.sin(angle)) / 2

                x: (index === 0 ? -6 : parent.width + 4) + 1.1 * Math.cos(angle)
                y: parent.height / 2 + 2 * Math.sin(angle)
                width: 1.1 + 0.55 * twinkle
                height: width
                radius: width / 3
                color: Theme.m3Primary
                opacity: 0.2 + 0.33 * twinkle
            }
        }
    }
}
