import QtQuick
import "../.."

Item {
    id: root

    property bool checked: false
    property string accessibleLabel: parent?.controlLabel || ""
    signal toggled()

    implicitWidth: 46
    implicitHeight: 26
    opacity: enabled ? 1 : 0.5
    activeFocusOnTab: enabled
    Accessible.name: accessibleLabel
    Accessible.role: Accessible.CheckBox
    Accessible.checkable: true
    Accessible.checked: checked
    Accessible.onPressAction: toggled()
    Keys.onSpacePressed: toggled()
    Keys.onReturnPressed: toggled()

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? Theme.m3Primary : Theme.m3SurfaceHighest
        border.width: root.activeFocus ? 1 : 0
        border.color: root.checked ? Theme.m3OnPrimary : Theme.m3Primary
        Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.easeOut } }
    }

    Rectangle {
        id: knob
        width: root.checked ? 18 : 14
        height: width
        radius: width / 2
        y: (parent.height - height) / 2
        x: Util.clamp(knobMotion.position.x, 3, Math.max(3, parent.width - width - 3))
        color: root.checked ? Theme.m3OnPrimary : Theme.m3OnSurfaceVariant
        scale: press.pressed || drag.active ? 0.92 : 1
        transform: MotionStretch {
            origin: Qt.point(knob.width / 2, knob.height / 2)
            velocity: Qt.point(knobMotion.velocity.x, 0)
            fullSpeed: Motion.controlStretchSpeed / 2
        }

        Behavior on width { NumberAnimation { duration: Motion.press; easing.type: Motion.easeOut } }
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Behavior on scale {
            NumberAnimation { duration: press.pressed || drag.active ? Motion.press : Motion.release; easing.type: Motion.easeOut }
        }
    }

    MotionSpring {
        id: knobMotion
        target: Qt.vector4d(drag.active ? Util.clamp(drag.grabX + drag.activeTranslation.x, 3, root.width - knob.width - 3)
            : root.checked ? root.width - knob.width - 3 : 3, 0, 0, 0)
        tracking: drag.trackingKnob
        response: Motion.controlResponse
        dampingRatio: Motion.controlDamping
    }

    DragHandler {
        id: drag
        target: null
        yAxis.enabled: false
        enabled: root.enabled
        property bool trackingKnob: false
        property bool canceled: false
        property real grabX: 0
        property bool previewChecked: root.checked
        onActiveTranslationChanged: {
            if (active)
                previewChecked = centroid.position.x > root.width / 2;
        }
        onActiveChanged: {
            if (active) {
                canceled = false;
                grabX = knob.x;
                trackingKnob = true;
                previewChecked = centroid.position.x > root.width / 2;
            } else {
                trackingKnob = false;
                Qt.callLater(() => {
                    if (!active && !canceled && previewChecked !== root.checked)
                        root.toggled();
                });
            }
        }
        onCanceled: canceled = true
    }

    MouseArea {
        id: press
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: { root.forceActiveFocus(); root.toggled(); }
    }
}
