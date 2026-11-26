import Quickshell
import "../.."
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: root

    required property var modelData

    screen: modelData
    visible: !root.fullscreen
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.barHeight
    color: Theme.glassShell
    exclusiveZone: Theme.barHeight
    exclusionMode: ExclusionMode.Normal
    focusable: false

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "lunara-bar"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    readonly property var monitor: Hyprland.monitorFor(modelData)
    readonly property bool fullscreen: monitor && monitor.activeWorkspace
        ? monitor.activeWorkspace.hasFullscreen
        : false
    readonly property int activeId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 1
    readonly property int baseId: Math.floor((Math.max(1, activeId) - 1) / 100) * 100 + 1
    readonly property int groupIndex: Math.max(0, Math.floor((activeId - baseId) / 10))
    readonly property int groupBase: baseId + groupIndex * 10

    readonly property var workspaces: Hyprland.workspaces.values || []
    readonly property var player: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink ? sink.audio : null
    readonly property bool muted: audio ? audio.muted : false
    readonly property real volume: audio ? audio.volume : 0
    readonly property var netDevice: findNetDevice()
    readonly property bool netConnected: netDevice ? netDevice.connected : false
    readonly property bool wifi: netDevice ? netDevice.type === DeviceType.Wifi : false
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery && battery.isPresent && battery.percentage > 0

    function workspaceExists(id) {
        for (let i = 0; i < workspaces.length; i++) {
            if (workspaces[i].id === id)
                return true;
        }
        return false;
    }

    function focusWorkspace(id) {
        Hyprland.dispatch("hl.dsp.focus({ workspace = " + id + " })");
    }

    function findNetDevice() {
        const devices = Networking.devices.values || [];
        let fallback = null;
        for (let i = 0; i < devices.length; i++) {
            const device = devices[i];
            if (device.type !== DeviceType.Wifi && device.type !== DeviceType.Wired)
                continue;
            if (device.connected)
                return device;
            if (!fallback)
                fallback = device;
        }
        return fallback;
    }

    function netName() {
        const device = root.netDevice;
        if (!device)
            return "Offline";
        if (device.type === DeviceType.Wifi) {
            const networks = device.networks.values || [];
            for (let i = 0; i < networks.length; i++) {
                if (networks[i].connected)
                    return networks[i].name;
            }
            return Networking.wifiEnabled ? "Wi-Fi" : "Wi-Fi off";
        }
        return "Wired";
    }

    function adjustVolume(delta) {
        if (!root.audio)
            return;
        root.audio.muted = false;
        root.audio.volume = Util.clamp(root.audio.volume + delta, 0, 1);
    }

    SystemClock {
        id: clock
        precision: Config.clockShowSeconds ? SystemClock.Seconds : SystemClock.Minutes
        enabled: true
    }

    // A single hairline keeps the bar attached to the wallpaper without a
    // heavy shadow or a rounded slab.
    Rectangle {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: 1
        color: Theme.glassBorder
    }

    Row {
        anchors {
            left: parent.left
            leftMargin: 10
            verticalCenter: parent.verticalCenter
        }
        spacing: 8

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
                width: 18
                anchors.verticalCenter: parent.verticalCenter
                text: "#" + (root.groupIndex + 1)
                color: Theme.m3Outline
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
                horizontalAlignment: Text.AlignHCenter
            }

            Repeater {
                model: 10

                delegate: Item {
                    id: slotItem
                    width: 20
                    height: 22

                    readonly property int slot: root.groupBase + index
                    readonly property bool active: root.activeId === slot
                    readonly property bool occupied: root.workspaceExists(slot)
                    property bool hovered: false

                    Squircle {
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        radius: 4
                        color: slotItem.active
                            ? Theme.m3Primary
                            : slotItem.hovered
                                ? Theme.glassPanelHover
                                : slotItem.occupied
                                    ? Theme.glassPanel
                                    : "transparent"
                        opacity: slotItem.active ? 1 : (slotItem.occupied ? 1 : 0.55)
                    }

                    Text {
                        anchors.centerIn: parent
                        text: index + 1
                        color: slotItem.active
                            ? Theme.m3OnPrimary
                            : slotItem.occupied
                                ? Theme.m3OnSurface
                                : Theme.m3Outline
                        font.family: Theme.font
                        font.pixelSize: Theme.captionSize
                        font.weight: slotItem.active ? Font.Medium : Font.Normal
                    }

                    TouchArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: slotItem.hovered = true
                        onExited: slotItem.hovered = false
                        onClicked: root.focusWorkspace(slotItem.slot)
                    }
                }
            }
        }
    }

    Item {
        id: clockGroup
        anchors.centerIn: parent
        width: clockRow.implicitWidth
        height: Theme.barHeight

        Row {
            id: clockRow
            anchors.centerIn: parent
            spacing: 7

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(clock.date, Config.clockFormat)
                color: clockArea.containsMouse ? Theme.m3Primary : Theme.m3OnSurface
                font.family: Theme.font
                font.pixelSize: Theme.labelSize
                font.weight: Font.Medium
            }

            Rectangle {
                width: 1
                height: 10
                color: Theme.m3Outline
                opacity: 0.45
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(clock.date, "ddd dd MMM")
                color: clockArea.containsMouse ? Theme.m3OnSurface : Theme.m3OnSurfaceVariant
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
            }
        }

        TouchArea {
            id: clockArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: Ui.toggleControl(root.modelData.name)
        }
    }

    Row {
        anchors {
            right: parent.right
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        spacing: 10

        // Now playing. Title is the only text; controls are two glyphs.
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            visible: Config.showMedia && root.player !== null

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.player && root.player.isPlaying ? "\uf04c" : "\uf04b"
                color: Theme.m3Primary
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
                TouchArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    onClicked: if (root.player) root.player.togglePlaying()
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 190)
                text: root.player ? (root.player.trackTitle || root.player.identity || "") : ""
                color: Theme.m3OnSurfaceVariant
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
                elide: Text.ElideRight
                maximumLineCount: 1
                TouchArea {
                    anchors.fill: parent
                    onClicked: if (root.player) root.player.togglePlaying()
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\uf051"
                color: Theme.m3Outline
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
                visible: root.player && root.player.canGoNext
                TouchArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    onClicked: if (root.player) root.player.next()
                }
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7
            visible: tray.count > 0

            Repeater {
                id: tray
                model: SystemTray.items.values

                delegate: Item {
                    width: 16
                    height: 16

                    readonly property string iconPath: Quickshell.iconPath(modelData.icon, true)

                    Image {
                        anchors.fill: parent
                        source: parent.iconPath
                        sourceSize.width: 16
                        sourceSize.height: 16
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        visible: source.toString() !== ""
                    }

                    Text {
                        anchors.centerIn: parent
                        text: modelData.title ? modelData.title.charAt(0).toUpperCase() : "?"
                        color: Theme.m3OnSurfaceVariant
                        font.family: Theme.font
                        font.pixelSize: Theme.captionSize
                        visible: parent.iconPath === ""
                    }

                    TouchArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton && modelData.hasMenu)
                                modelData.display(root, mouse.x, mouse.y);
                            else
                                modelData.activate();
                        }
                    }
                }
            }
        }

        Item {
            width: 18
            height: 18
            anchors.verticalCenter: parent.verticalCenter
            visible: Config.showNetwork

            Text {
                anchors.centerIn: parent
                text: Util.networkIcon(root.netConnected, root.wifi)
                color: netArea.containsMouse ? Theme.m3Primary : (root.netConnected ? Theme.m3OnSurfaceVariant : Theme.m3Outline)
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
            }

            TouchArea {
                id: netArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: Ui.toggleControl(root.modelData.name)
            }
        }

        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: volumeRow.implicitWidth
            height: 20

            Row {
                id: volumeRow
                anchors.centerIn: parent
                spacing: 4

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Util.volumeIcon(root.volume, root.muted)
                    color: volumeArea.containsMouse ? Theme.m3Primary : Theme.m3OnSurfaceVariant
                    font.family: Theme.font
                    font.pixelSize: Theme.captionSize
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.muted ? "off" : Util.percent(root.volume)
                    color: root.muted ? Theme.m3Outline : Theme.m3OnSurfaceVariant
                    font.family: Theme.font
                    font.pixelSize: Theme.captionSize
                    width: 20
                }
            }

            TouchArea {
                id: volumeArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton)
                        Quickshell.execDetached(["pavucontrol"]);
                    else if (root.audio)
                        root.audio.muted = !root.audio.muted;
                }
                onWheel: (wheel) => {
                    root.adjustVolume(wheel.angleDelta.y > 0 ? 0.05 : -0.05);
                }
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            visible: Config.showBattery && root.hasBattery

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Util.batteryIcon(root.battery ? root.battery.percentage : 0,
                    root.battery ? root.battery.state === UPowerDeviceState.Charging : false)
                color: Theme.m3OnSurfaceVariant
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.battery ? Math.round(root.battery.percentage) : 0
                color: Theme.m3OnSurfaceVariant
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
            }
        }

        Item {
            width: 18
            height: 18
            anchors.verticalCenter: parent.verticalCenter

            Text {
                anchors.centerIn: parent
                text: "\uf011"
                color: powerArea.containsMouse ? Theme.m3Primary : Theme.m3OnSurfaceVariant
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
            }

            TouchArea {
                id: powerArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: Ui.togglePower(root.modelData.name)
            }
        }
    }
}
