pragma ComponentBehavior: Bound
import "../.."
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes

Scope {
    id: root

    required property var modelData
    property real cornerRadius: Config.screenCornerRadius
    property real presence: Config.showScreenCorners ? 1 : 0

    Behavior on cornerRadius { NumberAnimation { duration: Motion.normal; easing.type: Motion.easeOut } }
    Behavior on presence { NumberAnimation { duration: Motion.contentIn; easing.type: Motion.easeOut } }

    Variants {
        model: [false, true]
        delegate: PanelWindow {
            id: strip
            required property bool modelData
            readonly property bool bottomEdge: modelData
            implicitHeight: Math.ceil(root.cornerRadius)
            screen: root.modelData
            visible: Config.showScreenCorners || root.presence > 0
            focusable: false
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            mask: Region {}
            anchors { left: true; right: true; top: !strip.bottomEdge; bottom: strip.bottomEdge }
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "lunara-screen-corners"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Repeater {
                model: 2
                delegate: Shape {
                    id: corner

                    required property int index
                    x: index === 1 ? strip.width - width : 0
                    y: strip.bottomEdge ? strip.height - height : 0
                    width: root.cornerRadius
                    height: width
                    rotation: (strip.bottomEdge ? 3 - index : index) * 90
                    opacity: root.presence
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        fillColor: "#000000"
                        strokeWidth: -1
                        startX: 0
                        startY: 0
                        PathLine { x: corner.width; y: 0 }
                        PathAngleArc {
                            centerX: corner.width
                            centerY: corner.height
                            radiusX: corner.width
                            radiusY: corner.height
                            startAngle: -90
                            sweepAngle: -90
                            moveToStart: false
                        }
                        PathLine { x: 0; y: 0 }
                    }
                }
            }
        }
    }
}
