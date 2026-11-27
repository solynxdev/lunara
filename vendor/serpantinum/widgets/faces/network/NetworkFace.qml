import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import "../../.." as Serpantinum
import "../../../../.." as Lunara

Item {
    id: root

    property bool previewMode: false
    property bool pill: true
    property bool showIcon: true
    property bool showName: true
    property bool highlighted: false

    readonly property var devices: previewMode ? [] : Networking.devices.values
    readonly property bool wired: devices.some(device => device.type === DeviceType.Wired && device.connected)
    readonly property var wifi: {
        for (const device of devices) {
            if (device.type !== DeviceType.Wifi)
                continue;
            const active = device.networks.values.find(network => network.connected);
            if (active)
                return active;
        }
        return null;
    }
    readonly property int bars: previewMode ? 5 : Math.min(5, 1 + Math.floor((wifi?.signalStrength ?? 0) * 5))
    readonly property string glyph: wired ? "󰈀" : wifi || previewMode
        ? ["󰤯", "󰤟", "󰤢", "󰤥", "󰤨"][bars - 1] : Networking.wifiEnabled ? "󰤫" : "󰤮"
    readonly property string status: previewMode ? "Wi-Fi" : wired ? "Ethernet" : wifi?.name
        || (Networking.wifiEnabled ? "Disconnected" : "Wi-Fi off")
    readonly property bool connected: previewMode || wired || !!wifi
    readonly property alias blurBackdrop: backing

    Rectangle {
        id: backing
        anchors.fill: parent
        visible: root.pill
        radius: height / 2
        color: root.highlighted ? Qt.alpha(Lunara.Theme.m3PrimaryContainer, Lunara.Theme.glassShell.a)
            : Lunara.Theme.glassShell

        Behavior on color { ColorAnimation { duration: Lunara.Motion.fast } }
    }

    RowLayout {
        width: parent.width - 24
        anchors.centerIn: parent
        spacing: 10

        Text {
            visible: root.showIcon
            Layout.alignment: Qt.AlignVCenter | (label.visible ? Qt.AlignLeft : Qt.AlignHCenter)
            Layout.fillWidth: !label.visible
            horizontalAlignment: label.visible ? Text.AlignLeft : Text.AlignHCenter
            text: root.glyph
            color: root.connected ? Serpantinum.ThemeBackend.mauve : Serpantinum.ThemeBackend.subtext0
            font.family: Lunara.Theme.iconFont
            font.pixelSize: Math.max(11, root.height * 0.4)
        }

        Text {
            id: label
            visible: root.showName || !root.showIcon
            Layout.fillWidth: true
            text: root.status
            color: Serpantinum.ThemeBackend.text
            font.family: Lunara.Theme.font
            font.pixelSize: Math.max(11, root.height * 0.29)
            elide: Text.ElideRight
        }
    }
}
