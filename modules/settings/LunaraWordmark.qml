pragma ComponentBehavior: Bound
import "../.."
import "../../assets/sddm/lunara" as Art
import QtQuick

Item {
    id: root

    implicitWidth: 500
    implicitHeight: reference.implicitHeight + 42
    Accessible.role: Accessible.Graphic
    Accessible.name: "lunara"

    layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
    layer.effect: ArtworkBloom { strength: 0.68 }

    readonly property var columns: [0, 4, 14, 24, 34, 43, 53]
    readonly property var waves: [
        { lane: -1.5, cycles: 7, phase: 0.11, lift: 1.12 },
        { lane: -2.5, cycles: 9, phase: 0.28, lift: 0.94 },
        { lane: -0.5, cycles: 6, phase: 0.46, lift: 1.18 },
        { lane: 1.5, cycles: 8, phase: 0.61, lift: 1.04 },
        { lane: 2.5, cycles: 10, phase: 0.77, lift: 0.96 },
        { lane: 0.5, cycles: 11, phase: 0.93, lift: 1.10 }
    ]
    readonly property var points: [
        Qt.point(0.12, 0.29), Qt.point(0.81, 0.22), Qt.point(0.29, 0.58),
        Qt.point(0.96, 0.72), Qt.point(0.61, 0.98)
    ]
    readonly property real turn: 2 * Math.PI
    readonly property bool moving: visible && !Config.reduceMotion
    property real phase: 0

    readonly property real motionScale: Math.max(0.45, reference.font.pixelSize / 15)
    // Keep more than two logical pixels between letter baselines at the normal size.
    readonly property real laneSpacing: 4.9 * motionScale
    readonly property real lineHeight: reference.implicitHeight / reference.rows.length

    function glyphsFor(index) {
        const begin = columns[index];
        const end = columns[index + 1];
        const seam = columns[5];
        const glyphs = [];
        for (let row = 0; row < reference.rows.length; ++row) {
            const line = reference.rows[row];
            // The r's closing stroke shares a column with the last a.
            const sharedColumn = line[seam] === "|" ? 1 : 0;
            const left = begin === seam ? sharedColumn : 0;
            const right = end === seam ? sharedColumn : 0;
            for (let column = begin + left; column < Math.min(line.length, end + right); ++column) {
                if (line[column] !== " ")
                    glyphs.push({ glyph: line[column], column: column - begin, row: row,
                        seed: (column * 7 + row * 11) % 29 });
            }
        }
        return glyphs;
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
        visible: !root.moving
        anchors.centerIn: parent
        availableWidth: Math.max(1, root.width - 12)
        color: Theme.m3Primary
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
            model: root.moving ? root.waves : []

            delegate: Item {
                id: letter
                required property int index
                required property var modelData

                readonly property real angle: root.turn * (root.phase * modelData.cycles + modelData.phase)
                readonly property real warmth: (1 + Math.sin(angle)) / 2
                readonly property real depth: (y + 3 * root.laneSpacing) / (6 * root.laneSpacing)
                readonly property color ink: Qt.darker(
                    Qt.tint(Theme.m3Primary, Qt.alpha(Theme.m3Tertiary, 0.04 + 0.10 * warmth)),
                    1 + 0.17 * depth)

                x: root.columns[index] * metrics.advanceWidth + Math.cos(angle) * 0.6 * root.motionScale
                y: modelData.lane * root.laneSpacing - modelData.lift * Math.sin(angle) * root.motionScale
                width: (root.columns[index + 1] - root.columns[index]) * metrics.advanceWidth
                height: lettering.height

                Repeater {
                    model: root.points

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

                Repeater {
                    model: root.glyphsFor(letter.index)

                    delegate: Text {
                        id: glyph
                        required property var modelData

                        readonly property real angle: root.turn * (root.phase * (13 + modelData.seed % 8) + modelData.seed / 29)
                        readonly property real drift: (modelData.glyph === "$" ? 0.78 : 0.47) * root.motionScale

                        x: modelData.column * metrics.advanceWidth + Math.cos(angle) * drift * 0.75
                        y: modelData.row * root.lineHeight + Math.sin(angle) * drift
                        text: modelData.glyph
                        font: reference.font
                        textFormat: Text.PlainText
                        color: letter.ink
                    }
                }
            }
        }
    }
}
