import "../.."
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes

PanelWindow {
    id: root

    required property var modelData
    property real cornerRadius: Config.screenCornerRadius
    property real presence: Config.showScreenCorners ? 1 : 0

    screen: modelData
    visible: Config.showScreenCorners || presence > 0
    focusable: false
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    anchors { left: true; right: true; top: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "lunara-screen-corners"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Behavior on cornerRadius { NumberAnimation { duration: Motion.normal; easing.type: Motion.easeOut } }
    Behavior on presence { NumberAnimation { duration: Motion.contentIn; easing.type: Motion.easeOut } }

    Repeater {
        model: 4
        delegate: Shape {
            id: corner

            required property int index
            x: index === 1 || index === 2 ? root.width - width : 0
            y: index >= 2 ? root.height - height : 0
            width: root.cornerRadius
            height: width
            rotation: index * 90
            opacity: root.presence
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: Theme.base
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
