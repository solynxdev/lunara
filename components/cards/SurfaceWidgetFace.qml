pragma ComponentBehavior: Bound
import "../.."
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    required property string kind
    required property string scene
    property string screenName: ""
    property bool interactive: true
    property var options: ({})
    readonly property bool showSeconds: options.clockShowSeconds ?? Config.clockShowSeconds
    readonly property bool showBatteryPercent: options.showBatteryPercent ?? Config.showBatteryPercent
    readonly property bool clock24Hour: options.clock24Hour ?? Config.clock24Hour
    readonly property string clockFormat: Config.timeFormat(clock24Hour, showSeconds)
    property var selectedPlayer: null
    readonly property bool compact: scene !== "dashboard"
    readonly property string compactText: {
        switch (kind) {
        case "panelClock": return Qt.formatTime(clock.date, clockFormat);
        case "panelTrack": return player?.trackTitle || "Media";
        case "panelBattery":
            return battery?.isPresent && showBatteryPercent ? Math.round(battery.percentage * 100) + "%" : "";
        default: return "";
        }
    }
    readonly property string compactGlyph: {
        switch (kind) {
        case "panelVolume": return Util.volumeIcon(audio?.volume ?? 0, audio?.muted ?? true);
        case "panelNetwork": return Util.wifiGlyph;
        case "panelBluetooth": return "\uf294";
        case "panelBattery":
            return battery?.isPresent && !showBatteryPercent
                ? Util.batteryIcon(battery.percentage, battery.state === UPowerDeviceState.Charging) : "";
        case "panelDashboard": return "\uf009";
        case "panelNotifications": return "\uf0f3";
        case "panelSession": return "\uf011";
        default: return "";
        }
    }
    readonly property var players: Mpris.players.values
    readonly property var player: players.includes(selectedPlayer) ? selectedPlayer
        : players.find(item => item.isPlaying) || players[0] || null
    readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
    readonly property var bluetooth: Bluetooth.defaultAdapter
    readonly property var wifiNetwork: {
        for (const device of Networking.devices.values) {
            if (device.type === DeviceType.Wifi) {
                const connected = device.networks.values.find(network => network.connected);
                if (connected)
                    return connected;
            }
        }
        return null;
    }
    readonly property var connectedBluetooth: bluetooth?.devices.values.filter(device => device.connected) || []
    readonly property var battery: UPower.displayDevice
    readonly property var monitor: screenName
        ? Hyprland.monitors.values.find(item => item.name === screenName) : Hyprland.focusedMonitor
    readonly property int workspace: monitor?.activeWorkspace?.id ?? -1
    readonly property int workspaceBase: workspace > 0 ? Math.floor((workspace - 1) / 100) * 100 + 1 : 0

    Loader {
        anchors.fill: parent
        enabled: root.scene === "island" || root.interactive
        sourceComponent: root.scene === "island" ? compactReadout : ({
            panelCalendar: calendarPanel, panelClock: root.compact ? compactButton : clockPanel, panelControls: controlsPanel, panelMedia: mediaPanel,
            panelNotifications: root.compact ? compactButton : notificationsPanel,
            panelWorkspaces: workspacePanel, panelSession: root.compact ? compactButton : sessionPanel
        })[root.kind] || compactButton
    }

    SystemClock {
        id: clock
        enabled: root.visible && ["panelClock", "panelCalendar"].includes(root.kind)
        precision: root.showSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }


    function openCompact() {
        switch (kind) {
        case "panelClock": Ui.openCalendar("", screenName); break;
        case "panelNetwork": Ui.openSettings("wifi", screenName); break;
        case "panelBluetooth": Ui.openSettings("bluetooth", screenName); break;
        case "panelVolume": Ui.openSettings("sound", screenName); break;
        case "panelNotifications": Ui.openNotifications(screenName); break;
        case "panelSession": Ui.openPower(screenName); break;
        case "panelBattery": Ui.openSettings("power", screenName); break;
        default: Ui.openDashboard(screenName);
        }
    }

    Component {
        id: compactReadout

        Item {
            RowLayout {
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.width)
                spacing: Theme.spaceXSmall

                Text {
                    visible: text !== ""
                    text: root.compactGlyph
                    color: Theme.m3OnSurfaceVariant
                    font.family: Theme.iconFont
                    font.pixelSize: Theme.labelSize
                }

                Text {
                    visible: text !== ""
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.compactText
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.m3OnSurface
                    font.family: Theme.font
                    font.pixelSize: Theme.bodySize
                    font.weight: Theme.weightMedium
                }
            }
        }
    }

    Component {
        id: compactButton
        CanvasButton {
            quiet: true
            tonal: root.scene !== "island" && ["panelNetwork", "panelBluetooth", "panelVolume"].includes(root.kind)
            checked: tonal && (root.kind === "panelNetwork" ? Networking.wifiEnabled
                : root.kind === "panelBluetooth" ? root.bluetooth?.enabled ?? false : !!root.audio && !root.audio.muted)
            leftPadding: Theme.spaceXSmall
            rightPadding: Theme.spaceXSmall
            text: root.compactText
            glyph: root.compactGlyph
            visible: text !== "" || glyph !== ""
            Accessible.name: CanvasLayout.definition(root.kind, root.scene)?.label || ""
            onClicked: root.openCompact()
        }
    }

    Component {
        id: clockPanel
        DashboardPanel {
            rowSpacing: Theme.spaceXSmall
            Text {
                Layout.fillWidth: true
                text: Qt.formatTime(clock.date, root.clockFormat)
                color: Theme.m3OnSurface
                font.family: Theme.font
                font.pixelSize: Theme.headlineSize + Theme.gap
                font.weight: Theme.weightSemibold
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                text: Qt.formatDate(clock.date, "dddd, d MMMM")
                color: Theme.m3OnSurfaceVariant
                font.family: Theme.font
                font.pixelSize: Theme.bodySize
                elide: Text.ElideRight
            }
        }
    }

    Component {
        id: calendarPanel
        DashboardPanel {
            Calendar {
                Layout.fillWidth: true
                Layout.fillHeight: true
                stretchRows: true
                maximumDayHeight: Theme.spaceXLarge
                opensPlanner: true
                onDateChosen: (date) => Ui.openCalendar(date, root.screenName)
            }
        }
    }

    Component {
        id: controlsPanel
        DashboardPanel {
            RowLayout {
                Layout.fillWidth: true
                visible: !!root.audio
                spacing: Theme.gap
                CanvasButton {
                    glyph: Util.volumeIcon(root.audio?.volume || 0, root.audio?.muted || false)
                    checked: root.audio?.muted || false
                    Accessible.name: checked ? "Unmute" : "Mute"
                    onClicked: if (root.audio) root.audio.muted = !root.audio.muted
                }
                ValueSlider {
                    Layout.fillWidth: true
                    Accessible.name: "Output volume"
                    suffix: "%"
                    value: (root.audio?.volume || 0) * 100
                    onMoved: (amount) => {
                        if (root.audio) {
                            root.audio.volume = amount / 100;
                        }
                    }
                }
                CanvasButton {
                    glyph: "\uf013"
                    Accessible.name: "Sound settings"
                    onClicked: Ui.openSettings("sound", root.screenName)
                }
            }
            RowLayout {
                Layout.fillWidth: true
                visible: wifi.visible || bluetooth.visible
                spacing: Theme.spaceMedium

                DashboardSwitch {
                    id: wifi
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    visible: Networking.wifiHardwareEnabled
                    label: "Wi-Fi"
                    glyph: Util.wifiGlyph
                    detail: "Wi-Fi settings"
                    status: !checked ? "Off" : root.wifiNetwork?.name || "Disconnected"
                    checked: Networking.wifiEnabled
                    onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
                    onOpenDetails: Ui.openSettings("wifi", root.screenName)
                }
                DashboardSwitch {
                    id: bluetooth
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    visible: !!root.bluetooth
                    label: "Bluetooth"
                    glyph: "\uf294"
                    detail: "Bluetooth settings"
                    status: !checked ? "Off" : root.connectedBluetooth.length > 1
                        ? root.connectedBluetooth.length + " connected"
                        : root.connectedBluetooth[0]?.name || "Disconnected"
                    checked: root.bluetooth?.enabled ?? false
                    onToggled: if (root.bluetooth) root.bluetooth.enabled = !root.bluetooth.enabled
                    onOpenDetails: Ui.openSettings("bluetooth", root.screenName)
                }
            }
        }
    }

    Component {
        id: mediaPanel
        DashboardPanel {
            MediaPopup {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: !!root.player
                expanded: true
                embedded: true
                player: root.player
                players: root.players
                onPlayerSelected: (player) => root.selectedPlayer = player
            }
            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                visible: !root.player
                spacing: Theme.spaceXSmall
                Squircle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: Theme.controlHeight
                    implicitHeight: implicitWidth
                    radius: Theme.radiusCard
                    color: Theme.m3SurfaceHighest
                    Text {
                        anchors.centerIn: parent
                        text: "\uf001"
                        font.family: Theme.iconFont
                        font.pixelSize: Theme.bodySize
                        color: Theme.m3OnSurfaceVariant
                    }
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Nothing playing"
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                    color: Theme.m3OnSurfaceVariant
                }
            }
        }
    }

    Component {
        id: notificationsPanel
        DashboardPanel {
            id: notices
            verticalPadding: Math.min(Theme.spaceSmall, height * 0.1)
            rowSpacing: Theme.spaceXSmall
            readonly property int lineHeight: Theme.labelSize + Theme.spaceXSmall
            readonly property int rowCount: Math.max(0, Math.min(2,
                Math.floor((height - 2 * verticalPadding - noticeHeader.implicitHeight)
                    / (lineHeight + rowSpacing))))

            RowLayout {
                id: noticeHeader
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: Notif.unread ? "Notifications · " + Notif.unread + " unread" : "Notifications"
                    color: Theme.m3OnSurface
                    font.family: Theme.font
                    font.pixelSize: Theme.bodySize
                    elide: Text.ElideRight
                }
                CanvasButton {
                    implicitHeight: Theme.spaceXLarge
                    text: "View all"
                    onClicked: Ui.openNotifications(root.screenName)
                }
            }
            Repeater {
                model: Notif.history.slice(0, notices.rowCount)
                delegate: Text {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: notices.lineHeight
                    verticalAlignment: Text.AlignVCenter
                    text: (modelData.appName || "Notification") + " · " + modelData.summary
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.m3OnSurfaceVariant
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                }
            }
        }
    }

    Component {
        id: workspacePanel
        GlassCard {
            radius: height / 2
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.spaceMedium
                anchors.rightMargin: Theme.gap
                Text {
                    text: "#" + (selector.visibleGroup / 10 + 1)
                    color: Theme.m3OnSurfaceVariant
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                }
                WorkspaceCarousel {
                    id: selector
                    Layout.fillWidth: true
                    Layout.preferredHeight: implicitHeight
                    activeIndex: root.workspace > 0 ? root.workspace - root.workspaceBase : -1
                    totalSlots: 100
                    screenName: root.screenName
                    draggable: true
                    occupied: index => Hyprland.workspaces.values.some(workspace => workspace.id === root.workspaceBase + index)
                    onSelected: index => {
                        if (root.workspaceBase > 0)
                            Hyprland.dispatch("hl.dsp.focus({ workspace = " + (root.workspaceBase + index) + " })");
                    }
                }
            }
        }
    }

    Component {
        id: sessionPanel
        RowLayout {
            Item { Layout.fillWidth: true }
            CanvasButton { text: "Settings"; onClicked: Ui.openSettings("", root.screenName) }
            CanvasButton { text: "Session"; visible: Config.showPower; onClicked: Ui.openPower(root.screenName) }
        }
    }
}
