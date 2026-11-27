import Quickshell
import "../.."
import Quickshell.Wayland
import QtQuick

// One click-away layer per monitor, mapped only while an island-hosted surface
// is open. It sits in the Top layer so the island (Overlay) stays above it.
// The scrim is intentionally light: the surface is smoke glass, not a modal.
// It takes no keyboard focus; Escape and the focus grab live on the island.
PanelWindow {
    id: root

    required property var modelData

    readonly property string screenName: modelData ? String(modelData.name) : ""
    readonly property bool launcherHere: Ui.launcherFor(screenName)
    readonly property bool active: launcherHere || (!Ui.isFullscreenOn(screenName) && Ui.surfaceFor(screenName) !== "")

    property real progress: active ? 1 : 0

    screen: modelData
    visible: active || progress > 0.01
    color: "transparent"
    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    focusable: false

    mask: Region {
        item: root.active ? scrimInput : null
    }

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "lunara-surface-backdrop"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Behavior on progress {
        NumberAnimation {
            duration: root.active ? Motion.overlay : Motion.fast
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.active ? Motion.quickOut : Motion.quickIn
        }
    }

    Rectangle {
        id: scrimInput
        anchors.fill: parent
        color: Theme.glassScrim
        opacity: root.progress

        MouseArea {
            anchors.fill: parent
            enabled: root.active
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            cursorShape: Qt.ArrowCursor
            onClicked: {
                if (root.launcherHere)
                    Ui.closeLauncher();
                else if (Ui.surfaceFor(root.screenName) !== "")
                    Ui.closeAll();
            }
        }
    }
}
