import Quickshell
import "../.."
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property string screenName: ""
    readonly property real preferredWidth: 418
    readonly property real preferredHeight: body.implicitHeight + 2 * Theme.spaceMedium

    function run(action) {
        Ui.closePower();
        if (action.id === "lock")
            Lock.lock();
        else
            Quickshell.execDetached(action.command);
    }

    ColumnLayout {
        id: body
        width: parent.width - 2 * Theme.spaceMedium
        x: Theme.spaceMedium
        y: Theme.spaceMedium
        spacing: Theme.spaceSmall

        RowLayout {
            Layout.fillWidth: true

            Text {
                Layout.fillWidth: true
                text: "Session"
                color: Theme.m3OnSurface
                font.family: Theme.font
                font.pixelSize: Theme.titleSize
                font.weight: Theme.weightMedium
            }
            CanvasButton {
                glyph: "\uf00d"
                quiet: true
                Accessible.name: "Close session menu"
                onClicked: Ui.closePower()
            }
        }

        Text {
            Layout.fillWidth: true
            text: "Hold an action to confirm"
            color: Theme.m3OnSurfaceVariant
            font.family: Theme.font
            font.pixelSize: Theme.labelSize
        }

        DashboardPanel {
            Layout.fillWidth: true
            Repeater {
                model: [
                    { id: "lock", label: "Lock", glyph: "\uf023", hold: 400 },
                    { label: "Suspend", glyph: "\uf186", hold: 550, command: ["systemctl", "suspend"] },
                    { label: "Log out", glyph: "\uf2f5", hold: 800, command: ["hyprctl", "dispatch", "hl.dsp.exit()"] },
                    { label: "Restart", glyph: "\uf2f9", hold: 800, command: ["systemctl", "reboot"] },
                    { label: "Shut down", glyph: "\uf011", hold: 950, command: ["systemctl", "poweroff"] }
                ]
                CanvasButton {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData.label
                    glyph: modelData.glyph
                    holdDuration: modelData.hold
                    Accessible.description: "Hold to confirm"
                    onHeld: root.run(modelData)
                }
            }
        }
    }
}
