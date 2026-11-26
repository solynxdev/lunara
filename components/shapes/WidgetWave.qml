import QtQuick
import QtQuick.Shapes

Item {
    id: root

    required property color ink
    required property color track
    property real progress: -1

    readonly property real inset: 2
    readonly property real span: Math.max(0, width - 2 * inset)
    readonly property string wavePath: {
        const center = height / 2;
        const amplitude = height * 0.40;
        const halfWave = span / 8;
        let path = "M " + inset + " " + center;
        for (let i = 0; i < 8; i++) {
            const x = inset + i * halfWave;
            const peak = center + (i % 2 === 0 ? -amplitude : amplitude);
            path += " C " + (x + halfWave / 3) + " " + peak + " "
                + (x + halfWave * 2 / 3) + " " + peak + " " + (x + halfWave) + " " + center;
        }
        return path;
    }

    component Stroke: Shape {
        id: stroke

        required property color ink

        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: stroke.ink
            strokeWidth: 2.5
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            PathSvg { path: root.wavePath }
        }
    }

    Stroke {
        anchors.fill: parent
        ink: root.track
    }

    Item {
        width: root.inset + root.span * Math.max(0, Math.min(1, root.progress)) + (root.progress >= 1 ? root.inset : 0)
        height: parent.height
        visible: root.progress > 0
        clip: true

        Stroke {
            width: root.width
            height: root.height
            ink: root.ink
        }
    }
}
