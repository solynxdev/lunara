import QtQuick
import "../.."

// A clickable theme preview. Colours come from Theme.preview() so the card can
// render every theme without switching to it first.
Item {
    id: root

    property var themeData: null
    property bool selected: false
    readonly property bool hovered: hover.containsMouse
    property bool deEmphasized: false
    property int neighborDirection: 0
    signal picked(string id)

    readonly property var palette: themeData ? Theme.preview(themeData) : Theme.preview(Theme.fallbackTheme())

    implicitWidth: 150
    implicitHeight: 84

    Item {
        id: artwork
        anchors.fill: parent
        anchors.margins: Theme.spaceXSmall
        anchors.leftMargin: Math.max(Theme.spaceXSmall, root.width * 0.02 + 2)
        anchors.rightMargin: anchors.leftMargin
        transform: Translate {
            x: root.neighborDirection * 2
            Behavior on x { NumberAnimation { duration: Motion.release; easing.type: Motion.easeOut } }
        }
        scale: hover.pressed ? Motion.pressedScale : root.hovered ? 1.04 : root.deEmphasized ? 0.97 : 1

        Behavior on scale {
            NumberAnimation { duration: hover.pressed ? Motion.press : Motion.release; easing.type: Motion.easeOut }
        }

        GlassCard {
            id: preview
            anchors.fill: parent
            color: root.palette.m3SurfaceLow
            borderWidth: root.selected ? 2 : 1
            borderColor: root.selected ? Theme.m3Primary : (hover.containsMouse ? Theme.m3Outline : Theme.glassBorder)
            clipContent: false
            Behavior on borderColor { ColorAnimation { duration: Motion.fast } }
            Behavior on borderWidth { NumberAnimation { duration: Motion.fast } }
        }

        // Mini window: title strip, accent pill, and four palette dots.
        Squircle {
            anchors {
                left: parent.left; right: parent.right; top: parent.top
                leftMargin: Theme.spaceSmall; rightMargin: Theme.spaceSmall; topMargin: Theme.spaceSmall
            }
            height: 6
            radius: 3
            color: root.palette.m3SurfaceHigh
        }

        Squircle {
            anchors {
                left: parent.left; top: parent.top
                leftMargin: Theme.spaceSmall; topMargin: Theme.spaceLarge
            }
            width: 38
            height: 6
            radius: 3
            color: root.palette.m3Primary
        }

        Row {
            anchors {
                left: parent.left; bottom: parent.bottom
                leftMargin: Theme.spaceSmall; bottomMargin: Theme.spaceSmall
            }
            spacing: Theme.spaceXSmall

            Repeater {
                model: [
                    root.palette.m3OnSurface,
                    root.palette.m3OnSurfaceVariant,
                    root.palette.m3SecondaryContainer,
                    root.palette.m3Primary
                ]
                delegate: Squircle {
                    required property color modelData
                    width: 9
                    height: 9
                    radius: 4.5
                    color: modelData
                    borderWidth: 1
                    borderColor: root.palette.base
                }
            }
        }

        Text {
            anchors {
                left: parent.left; right: parent.right; bottom: parent.bottom
                leftMargin: Theme.spaceSmall; rightMargin: Theme.spaceSmall; bottomMargin: Theme.spaceXLarge
            }
            text: root.themeData ? (root.themeData.name || root.themeData.id) : ""
            color: root.palette.m3OnSurface
            font.family: Theme.font
            font.pixelSize: Theme.labelSize
            font.weight: Theme.weightMedium
            elide: Text.ElideRight
        }
    }

    TouchArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        actionName: root.themeData ? root.themeData.name || root.themeData.id : ""
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.themeData) root.picked(root.themeData.id)
        onKeyboardActivated: if (root.themeData) root.picked(root.themeData.id)
    }
}
