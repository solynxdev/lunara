import QtQuick
import "../.."
import QtQuick.Shapes

// Ported from the user's Solara shell, components/InvertedCorner.qml.
// A quarter-round cutout that blends into the screen edge at a floating notch.
Item {
    id: root

    property real size: 16
    property color color: "#000000"
    property bool mirrorHorizontal: false
    property color borderColor: "transparent"
    property real borderWidth: 0
    property string borderSide: "top"
    width: size
    height: size

    transform: Scale {
        origin.x: root.width / 2
        origin.y: root.height / 2
        xScale: root.mirrorHorizontal ? -1 : 1
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.color
            strokeWidth: 0
            PathMove { x: 0; y: 0 }
            PathLine { x: root.size; y: 0 }
            PathAngleArc {
                centerX: root.size
                centerY: root.size
                radiusX: root.size
                radiusY: root.size
                startAngle: -90
                sweepAngle: -90
                moveToStart: false
            }
            PathLine { x: 0; y: root.size }
            PathLine { x: 0; y: 0 }
        }
    }

    Shape {
        anchors.fill: parent
        visible: root.borderWidth > 0
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.borderColor
            strokeWidth: root.borderWidth
            PathAngleArc {
                centerX: root.size
                centerY: root.size
                radiusX: root.size
                radiusY: root.size
                startAngle: -90
                sweepAngle: -90
                moveToStart: true
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.borderColor
            strokeWidth: root.borderSide === "top" ? root.borderWidth : 0
            PathMove { x: 0; y: 0 }
            PathLine { x: root.size; y: 0 }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.borderColor
            strokeWidth: root.borderSide === "left" ? root.borderWidth : 0
            PathMove { x: 0; y: 0 }
            PathLine { x: 0; y: root.size }
        }
    }
}
