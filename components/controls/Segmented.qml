import QtQuick
import "../.."

// Equal-width segmented control with a sliding highlight. `options` is an array
// of { value, label } objects; `current` holds the selected value.
Item {
    id: root

    property var options: []
    property var current: null
    signal selected(var value)

    implicitWidth: Math.max(120, options.length * 76)
    implicitHeight: Theme.controlHeight
    opacity: enabled ? 1 : 0.5

    readonly property int count: options.length
    readonly property real segmentWidth: count > 0 ? width / count : 0

    function indexOfValue(value) {
        for (let i = 0; i < options.length; i++) {
            if (root.options[i].value === value)
                return i;
        }
        return 0;
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.glassInset
    }

    Rectangle {
        id: highlight
        width: root.segmentWidth - 4
        height: parent.height - 4
        y: 2
        x: Util.clamp(selectionMotion.position.x, 2, Math.max(2, root.width - width - 2))
        radius: height / 2
        color: Theme.m3SecondaryContainer
        transform: MotionStretch {
            origin: Qt.point(highlight.width / 2, highlight.height / 2)
            velocity: Qt.point(selectionMotion.velocity.x, 0)
            amount: Motion.cardStretch
        }
    }

    MotionSpring {
        id: selectionMotion
        target: Qt.vector4d(root.indexOfValue(root.current) * root.segmentWidth + 2, 0, 0, 0)
        response: Motion.controlResponse
        dampingRatio: Motion.controlDamping
    }

    Row {
        anchors.fill: parent

        Repeater {
            model: root.options

            delegate: Item {
                required property var modelData
                width: root.segmentWidth
                height: root.height

                Text {
                    anchors.centerIn: parent
                    text: modelData.label
                    color: root.current === modelData.value ? Theme.m3OnSecondaryContainer : Theme.m3OnSurfaceVariant
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                    font.weight: root.current === modelData.value ? Font.Medium : Font.Normal
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                }

                TouchArea {
                    anchors.fill: parent
                    enabled: root.enabled
                    actionName: modelData.label
                    feedbackRadius: height / 2
                    Accessible.selected: root.current === modelData.value
                    onKeyboardActivated: root.selected(modelData.value)
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selected(modelData.value)
                }
            }
        }
    }
}
