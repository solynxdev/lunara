pragma ComponentBehavior: Bound
import "../.."
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root
    readonly property real preferredContentWidth: 640
    property string logo: ""
    property var specs: []
    property real phase: 0
    spacing: Theme.spaceMedium

    Process {
        running: true
        command: ["fastfetch", "--config", "none", "--logo-type", "small", "--pipe", "true", "--structure", "None"]
        stdout: StdioCollector {
            onStreamFinished: root.logo = text.replace(/\s+$/, "")
        }
    }
    Process {
        running: true
        command: ["fastfetch", "--config", "none", "--structure", "OS:Host:Kernel:CPU:GPU:Memory", "--format", "json"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim())
                    return;
                try {
                    const rows = [];
                    const gib = value => (value / (1024 ** 3)).toFixed(1) + " GiB";
                    for (const entry of JSON.parse(text)) {
                        const data = entry.result;
                        if (!data)
                            continue;
                        const value = ({
                            OS: () => data.prettyName,
                            Host: () => [data.vendor, data.name].filter(Boolean).join(" "),
                            Kernel: () => [data.release, data.architecture].filter(Boolean).join(" · "),
                            CPU: () => data.cpu,
                            GPU: () => data.map(gpu => gpu.name).filter(Boolean).join("\n"),
                            Memory: () => gib(data.total)
                        })[entry.type]?.();
                        if (value)
                            rows.push({ label: ({ OS: "Operating system", Host: "Device" })[entry.type] || entry.type, value });
                    }
                    root.specs = rows;
                } catch (error) {
                    root.specs = [];
                }
            }
        }
    }

    NumberAnimation on phase {
        running: root.visible && root.logo !== "" && !Config.reduceMotion
        from: 0
        to: 2 * Math.PI
        duration: 9000
        loops: Animation.Infinite
    }

    Item {
        Layout.alignment: Qt.AlignHCenter
        implicitWidth: mark.implicitWidth + 32
        implicitHeight: mark.implicitHeight + 16
        visible: root.logo !== ""

        Text {
            id: mark
            anchors.centerIn: parent
            text: root.logo
            textFormat: Text.PlainText
            font.family: Theme.monoFont
            font.pixelSize: Theme.titleSize
            color: Theme.m3Primary
            transform: Translate { y: Config.reduceMotion ? 0 : Math.sin(root.phase * 2) * 2 }
        }
        Repeater {
            model: Config.reduceMotion ? 0 : 12
            delegate: Rectangle {
                required property int index
                readonly property real angle: root.phase * (2 + index % 3) + index * 2.39996
                x: parent.width / 2 + (parent.width * 0.33 + index % 4) * Math.cos(index * 2.39996) + 5 * Math.cos(angle)
                y: parent.height * (index + 1) / 13 + 4 * Math.sin(angle)
                width: 1.5 + 0.7 * Math.sin(angle)
                height: width
                radius: width / 2
                color: index % 3 === 0 ? Theme.m3Tertiary : Theme.m3Primary
                opacity: 0.45
            }
        }
    }

    Repeater {
        model: root.specs
        delegate: SettingRow {
            required property var modelData
            Layout.fillWidth: true
            title: modelData.label
            description: modelData.value
        }
    }

    Text {
        Layout.alignment: Qt.AlignHCenter
        visible: root.specs.length === 0
        text: "Device details unavailable"
        color: Theme.m3OnSurfaceVariant
        font.family: Theme.font
        font.pixelSize: Theme.bodySize
    }
}
