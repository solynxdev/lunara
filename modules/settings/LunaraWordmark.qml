import "../.."
import QtQuick

Item {
    id: root

    implicitWidth: 252
    implicitHeight: 88

    Accessible.role: Accessible.Graphic
    Accessible.name: "lunara"

    readonly property var glyphs: [
        ["11000", "01000", "01000", "01000", "01000", "01000", "00110"],
        ["00000", "00000", "10001", "10001", "10001", "10011", "01101"],
        ["00000", "00000", "10110", "11001", "10001", "10001", "10001"],
        ["00000", "00000", "01110", "00001", "01111", "10001", "01111"],
        ["00000", "00000", "10110", "11001", "10000", "10000", "10000"],
        ["00000", "00000", "01110", "00001", "01111", "10001", "01111"]
    ]
    readonly property real pixel: Math.max(1, Math.floor(Math.min(width / 37, height / 11)))
    property real time: 0
    property real hoverAmount: hover.hovered && !Config.reduceMotion ? 1 : 0
    Behavior on hoverAmount { NumberAnimation { duration: Motion.slow; easing.type: Motion.easeOut } }

    HoverHandler { id: hover }

    FrameAnimation {
        running: root.visible && !Config.reduceMotion
        onTriggered: root.time += Math.min(frameTime, 0.04)
    }

    Row {
        anchors.centerIn: parent
        spacing: root.pixel
        Repeater {
            model: root.glyphs
            delegate: Item {
                id: glyph
                required property var modelData
                required property int index
                width: 5 * root.pixel
                height: 7 * root.pixel
                readonly property real phase: root.time * 2.45 - index * 0.68
                readonly property real strength: Config.reduceMotion ? 0 : root.pixel * (0.29 + 0.34 * root.hoverAmount)
                transform: [
                    Translate { y: glyph.strength * Math.sin(glyph.phase) },
                    Rotation {
                        origin.x: glyph.width / 2
                        origin.y: glyph.height
                        angle: (glyph.strength / root.pixel) * 4 * Math.cos(glyph.phase)
                    }
                ]
                Repeater {
                    model: 35
                    delegate: Rectangle {
                        required property int index
                        x: index % 5 * root.pixel
                        y: Math.floor(index / 5) * root.pixel
                        width: root.pixel
                        height: root.pixel
                        visible: glyph.modelData[Math.floor(index / 5)].charAt(index % 5) === "1"
                        color: Theme.m3Primary
                    }
                }
            }
        }
    }
}
