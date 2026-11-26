import "../.."
import QtQuick

MouseArea {
    id: root

    property string actionName: ""
    property real feedbackRadius: Theme.radiusSm
    property bool feedback: width <= 760 && height <= 112

    signal keyboardActivated()
    activeFocusOnTab: actionName !== ""
    cursorShape: enabled && actionName !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
    Accessible.role: actionName === "" ? Accessible.NoRole : Accessible.Button
    Accessible.name: actionName
    Accessible.onPressAction: activate()

    function activate() {
        if (enabled && actionName !== "")
            keyboardActivated();
    }

    Keys.onSpacePressed: (event) => { if (!event.isAutoRepeat) activate(); }
    Keys.onReturnPressed: (event) => { if (!event.isAutoRepeat) activate(); }

    Rectangle {
        id: highlight
        anchors.fill: parent
        radius: Math.min(height / 2, root.feedbackRadius)
        visible: root.feedback || root.activeFocus
        color: Theme.touchLight
        opacity: root.pressed && root.containsMouse ? 1 : root.activeFocus ? 0.78 : 0
        border.width: root.activeFocus ? 1 : 0
        border.color: Theme.m3Primary
        scale: root.pressed && root.containsMouse ? Motion.pressedScale : 1
        transform: MotionStretch {
            origin: Qt.point(highlight.width / 2, highlight.height / 2)
            amount: Motion.pressStretch
            velocity: Qt.point((1 - highlight.scale) * fullSpeed / (1 - Motion.pressedScale), 0)
        }
        Behavior on opacity {
            NumberAnimation { duration: root.pressed ? 0 : Motion.release; easing.type: Motion.easeOut }
        }
        Behavior on scale {
            NumberAnimation {
                duration: root.pressed ? Motion.press : Motion.release
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.quickOut
            }
        }
    }
}
