pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import "../.."

Item {
    id: root

    property alias from: slider.from
    property alias to: slider.to
    property alias stepSize: slider.stepSize
    property point selection: Qt.point(from, to)
    property var formatValue: amount => String(amount)
    property string accessibleLabel: ""
    readonly property string minimumText: formatValue(slider.first.value)
    readonly property string maximumText: formatValue(slider.second.value)
    readonly property bool dragging: slider.first.pressed || slider.second.pressed
    signal rangeMoved(real minimum, real maximum)

    implicitWidth: 240
    implicitHeight: Theme.controlHeight

    onSelectionChanged: slider.sync()

    Controls.RangeSlider {
        id: slider

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Math.max(1, labels.y)
        padding: Theme.spaceXSmall
        hoverEnabled: true
        snapMode: Controls.RangeSlider.SnapAlways
        first.onMoved: root.rangeMoved(first.value, second.value)
        second.onMoved: root.rangeMoved(first.value, second.value)
        Accessible.name: root.accessibleLabel

        function sync() {
            if (first.value !== root.selection.x || second.value !== root.selection.y)
                setValues(root.selection.x, root.selection.y);
        }

        Component.onCompleted: sync()

        background: Rectangle {
            x: slider.leftPadding + slider.first.handle.width / 2
            y: (slider.height - height) / 2
            width: Math.max(0, slider.availableWidth - slider.first.handle.width)
            height: Theme.spaceXSmall
            radius: height / 2
            color: Theme.m3SurfaceHighest

            Rectangle {
                x: Math.min(slider.first.visualPosition, slider.second.visualPosition) * parent.width
                width: Math.abs(slider.second.visualPosition - slider.first.visualPosition) * parent.width
                height: parent.height
                radius: height / 2
                color: slider.enabled ? Theme.m3Primary : Theme.m3OnSurfaceVariant
            }
        }

        first.handle: RangeHandle { node: slider.first; lower: true }
        second.handle: RangeHandle { node: slider.second }

        HoverHandler { cursorShape: Qt.SizeHorCursor }
    }

    Item {
        id: labels

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Theme.spaceXSmall
        anchors.rightMargin: Theme.spaceXSmall
        height: minLabel.implicitHeight

        Text {
            id: minLabel
            anchors.left: parent.left
            text: qsTr("Min %1").arg(root.minimumText)
            color: slider.first.pressed || slider.first.handle.activeFocus ? Theme.m3Primary : Theme.m3OnSurfaceVariant
            font.family: Theme.font
            font.pixelSize: Theme.labelSize
        }

        Text {
            anchors.right: parent.right
            text: qsTr("Max %1").arg(root.maximumText)
            color: slider.second.pressed || slider.second.handle.activeFocus ? Theme.m3Primary : Theme.m3OnSurfaceVariant
            font.family: Theme.font
            font.pixelSize: Theme.labelSize
        }
    }

    component RangeHandle: Item {
        id: handle

        required property var node
        property bool lower: false
        readonly property bool onLeft: lower !== slider.mirrored
        readonly property real separation: Math.abs(slider.second.visualPosition - slider.first.visualPosition)
            * Math.max(0, slider.availableWidth - width)
        readonly property real offset: Math.max(0, Theme.spaceMedium - separation) / 2 * (onLeft ? -1 : 1)

        implicitWidth: Theme.spaceXLarge
        implicitHeight: slider.height
        x: slider.leftPadding + node.visualPosition * (slider.availableWidth - width)
        y: (slider.height - height) / 2
        activeFocusOnTab: slider.enabled
        Accessible.role: Accessible.Slider
        Accessible.name: qsTr("%1, %2").arg(root.accessibleLabel).arg(lower ? qsTr("minimum") : qsTr("maximum"))
        Accessible.description: root.formatValue(node.value)

        containmentMask: QtObject {
            function contains(position: point): bool {
                if (position.x < 0 || position.x > handle.width || position.y < 0 || position.y > handle.height)
                    return false;
                const center = handle.width / 2 + (handle.onLeft ? 1 : -1) * handle.separation / 2;
                return handle.onLeft ? position.x <= center : position.x > center;
            }
        }

        Rectangle {
            x: (parent.width - width) / 2 + handle.offset
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.spaceSmall
            height: Theme.spaceMedium
            radius: width / 2
            color: slider.enabled ? Theme.m3Primary : Theme.m3OnSurfaceVariant
            border.width: handle.activeFocus ? 1 : 0
            border.color: Theme.m3OnPrimary
            scale: handle.node.pressed ? Motion.pressedScale : handle.node.hovered ? 1.12 : 1
            Behavior on scale {
                NumberAnimation { duration: Motion.fast; easing.type: Motion.easeOut }
            }
        }
    }
}
