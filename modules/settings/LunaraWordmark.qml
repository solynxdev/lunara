pragma ComponentBehavior: Bound
import "../.."
import "../../assets/sddm/lunara" as Art
import QtQuick

Item {
    id: root

    implicitWidth: 500
    implicitHeight: reference.implicitHeight + 22
    Accessible.role: Accessible.Graphic
    Accessible.name: "lunara"

    readonly property var columns: [0, 4, 14, 24, 34, 43, 53]
    readonly property var waves: [
        { cycles: 7, phase: 0.11, lift: 3.2 },
        { cycles: 9, phase: 0.28, lift: 2.8 },
        { cycles: 6, phase: 0.46, lift: 4.1 },
        { cycles: 8, phase: 0.61, lift: 3.5 },
        { cycles: 10, phase: 0.77, lift: 2.9 },
        { cycles: 11, phase: 0.93, lift: 3.7 }
    ]
    readonly property var points: [
        Qt.point(0.12, 0.29), Qt.point(0.81, 0.22), Qt.point(0.29, 0.58),
        Qt.point(0.96, 0.72), Qt.point(0.61, 0.98)
    ]
    readonly property real turn: 2 * Math.PI
    readonly property bool moving: visible && !Config.reduceMotion
    property real phase: 0

    function letterText(index) {
        const begin = columns[index];
        const end = columns[index + 1];
        const seam = columns[5];
        return reference.rows.map(row => {
            // The r's closing stroke shares a column with the last a.
            const sharedColumn = row[seam] === "|" ? 1 : 0;
            const left = begin === seam ? sharedColumn : 0;
            const right = end === seam ? sharedColumn : 0;
            return " ".repeat(left) + row.slice(begin + left, end + right);
        }).join("\n");
    }

    NumberAnimation on phase {
        running: root.moving
        from: 0
        to: 1
        duration: 48000
        loops: Animation.Infinite
    }

    Art.LunaraMark {
        id: reference
        visible: false
        availableWidth: Math.max(1, root.width - 12)
    }

    TextMetrics {
        id: metrics
        font: reference.font
        text: "M"
    }

    Item {
        id: lettering
        anchors.centerIn: parent
        width: metrics.advanceWidth * root.columns[root.columns.length - 1]
        height: reference.implicitHeight

        Repeater {
            model: root.waves

            delegate: Item {
                id: letter
                required property int index
                required property var modelData

                readonly property real angle: root.turn * (root.phase * modelData.cycles + modelData.phase)
                readonly property real elevation: root.moving ? Math.sin(angle) : 0
                readonly property color ink: root.moving
                    ? Qt.darker(Qt.tint(Theme.m3Primary, Qt.alpha(Theme.m3Tertiary, 0.07 + 0.07 * elevation)),
                        1 + 0.08 * (1 - elevation))
                    : Theme.m3Primary

                x: root.columns[index] * metrics.advanceWidth + (root.moving ? Math.cos(angle) * 0.6 : 0)
                y: -modelData.lift * elevation
                width: (root.columns[index + 1] - root.columns[index]) * metrics.advanceWidth
                height: lettering.height

                Repeater {
                    model: root.moving ? root.points : []

                    delegate: Rectangle {
                        id: point
                        required property int index
                        required property point modelData

                        readonly property real angle: letter.angle + root.turn * (0.18 * index + 0.12 * letter.index)
                        readonly property real twinkle: (1 + Math.sin(angle)) / 2

                        x: modelData.x * letter.width + Math.cos(angle) * (2 + index)
                        y: (modelData.y + (letter.index === 0 ? -0.04 : 0.03)) * letter.height
                            + Math.sin(angle) * (3 + index)
                        width: 1.2 + 1.1 * twinkle
                        height: width
                        radius: width / 4
                        color: point.index % 3 === 0 ? Theme.m3Tertiary : letter.ink
                        opacity: 0.16 + 0.39 * twinkle
                    }
                }

                Text {
                    text: root.letterText(letter.index)
                    font: reference.font
                    textFormat: Text.PlainText
                    color: letter.ink
                }
            }
        }
    }
}
