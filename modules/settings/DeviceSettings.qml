pragma ComponentBehavior: Bound
import "../.."
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

Flickable {
    id: root

    readonly property real preferredContentWidth: 640
    property string logo: ""
    property var specs: []
    property var drives: []
    property var detectedDisplays: []
    readonly property var monitors: Hyprland.monitors.values
    readonly property var displays: {
        if (monitors.length === 0)
            return detectedDisplays;
        return monitors.filter(monitor => !monitor.lastIpcObject?.disabled).map(monitor => {
            const output = monitor.lastIpcObject;
            return {
                label: monitor.name,
                value: [output?.model, displayMode(output), output?.scale > 1 ? output.scale + "× scale" : ""]
                    .filter(Boolean).join(" · ")
            };
        });
    }
    readonly property string unavailable: "Device details unavailable"

    clip: true
    contentWidth: Math.max(0, width - Theme.spaceSmall)
    contentHeight: details.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    Controls.ScrollBar.vertical: EdgeScrollbar {}

    function gib(value) {
        return (value / (1024 ** 3)).toFixed(1) + " GiB";
    }

    function displayMode(output) {
        if (!output?.width || !output?.height)
            return "";
        const hz = output.refreshRate > 0 ? " at " + Math.round(output.refreshRate * 10) / 10 + " Hz" : "";
        return output.width + " × " + output.height + hz;
    }

    function readSpecs(text) {
        try {
            const rows = [];
            for (const entry of JSON.parse(text)) {
                const data = entry.result;
                if (!data)
                    continue;
                switch (entry.type) {
                case "OS":
                    rows.push({ label: "Operating system", value: data.prettyName || data.name });
                    break;
                case "Host":
                    rows.push({ label: "PC", value: data.name || data.family || data.vendor });
                    break;
                case "Kernel":
                    rows.push({ label: "Kernel", value: [data.release, data.architecture].filter(Boolean).join(" · ") });
                    break;
                case "CPU":
                    rows.push({ label: "CPU", value: [data.cpu,
                        data.cores?.physical > 0 ? data.cores.physical + " cores" : "",
                        data.cores?.logical > 0 ? data.cores.logical + " threads" : ""].filter(Boolean).join(" · ") });
                    break;
                case "GPU":
                    data.forEach((gpu, index) => rows.push({
                        label: data.length > 1 ? "GPU " + (index + 1) : "GPU",
                        value: [gpu.name, gpu.memory?.dedicated?.total > 0 ? gib(gpu.memory.dedicated.total) : "", gpu.driver]
                            .filter(Boolean).join(" · ")
                    }));
                    break;
                case "Memory":
                    rows.push({ label: "Memory", value: gib(data.used) + " used · " + gib(data.total) + " total" });
                    break;
                case "Disk":
                    for (const disk of data) {
                        if (disk.bytes?.total > 0)
                            rows.push({ label: "Storage at " + disk.mountpoint,
                                value: [disk.filesystem, gib(disk.bytes.free) + " free", gib(disk.bytes.total) + " total"].join(" · ") });
                    }
                    break;
                case "Display":
                    root.detectedDisplays = data.map(display => ({ label: display.name || "Display", value: displayMode(display.output) }));
                    break;
                }
            }
            root.specs = rows.filter(row => row.value);
        } catch (error) {
            root.specs = [];
        }
    }

    Process {
        running: true
        command: ["fastfetch", "--config", "none", "--pipe", "true", "--structure", "None"]
        stdout: StdioCollector { onStreamFinished: root.logo = text.replace(/\s+$/, "") }
    }

    Process {
        running: true
        command: ["fastfetch", "--config", "none", "--structure", "OS:Host:Kernel:CPU:GPU:Memory:Disk:Display", "--format", "json"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) root.readSpecs(text) }
    }

    Process {
        running: true
        command: ["lsblk", "--nodeps", "--bytes", "--json", "--output", "NAME,MODEL,SIZE,TYPE,TRAN"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.drives = JSON.parse(text).blockdevices.filter(disk => disk.type === "disk" && disk.size > 0
                        && !/^(ram|zram)\d+$/.test(disk.name)).map(disk => ({
                            label: disk.model?.trim() || disk.name,
                            value: [root.gib(disk.size), disk.tran?.toUpperCase()].filter(Boolean).join(" · ")
                        }));
                } catch (error) {
                    root.drives = [];
                }
            }
        }
    }

    ColumnLayout {
        id: details
        width: root.contentWidth
        spacing: Theme.gap

        Item {
            id: artwork
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            implicitHeight: mark.implicitHeight + 24
            visible: root.logo !== ""
            readonly property var rows: root.logo.split("\n")
            readonly property int columns: Math.max(...rows.map(row => row.length))
            readonly property real lineHeight: mark.implicitHeight / Math.max(1, rows.length)
            readonly property bool moving: visible && !Config.reduceMotion
            property real phase: 0
            readonly property var glyphs: {
                const items = [];
                rows.forEach((row, y) => {
                    for (let x = 0; x < row.length; ++x)
                        if (row[x] !== " ")
                            items.push({ text: row[x], x, y, seed: (7 * x + 11 * y) % 29 });
                });
                return items;
            }

            NumberAnimation on phase {
                running: artwork.moving
                from: 0
                to: 2 * Math.PI
                duration: 32000
                loops: Animation.Infinite
            }

            Text {
                id: mark
                anchors.centerIn: parent
                visible: !artwork.moving
                text: root.logo
                textFormat: Text.PlainText
                font.family: Theme.monoFont
                font.pixelSize: Math.min(17, Math.max(5, Math.floor((artwork.width - 24) / (artwork.columns * 0.62))))
                color: Theme.m3Primary
            }

            TextMetrics { id: cell; font: mark.font; text: "M" }

            Item {
                anchors.centerIn: parent
                width: artwork.columns * cell.advanceWidth
                height: mark.implicitHeight

                Repeater {
                    model: artwork.moving ? artwork.glyphs : []
                    delegate: Text {
                        required property var modelData
                        readonly property real angle: artwork.phase * (7 + modelData.seed % 4) + modelData.seed * 0.24
                        x: modelData.x * cell.advanceWidth + 0.55 * Math.cos(angle)
                        y: modelData.y * artwork.lineHeight + 0.85 * Math.sin(angle)
                            + 1.25 * Math.sin(artwork.phase * 4 + modelData.y * 0.14)
                        text: modelData.text
                        font: mark.font
                        color: Qt.darker(Theme.m3Primary, 1.04 + 0.04 * Math.sin(angle))
                    }
                }
                Repeater {
                    model: artwork.moving ? 18 : 0
                    delegate: Rectangle {
                        required property int index
                        readonly property real angle: artwork.phase * (3 + index % 3) + index * 2.39996
                        x: parent.width / 2 + parent.width * 0.51 * Math.cos(index * 2.39996) + 7 * Math.cos(angle)
                        y: parent.height * (index + 1) / 19 + 5 * Math.sin(angle)
                        width: 1.5 + 0.6 * Math.sin(angle)
                        height: width
                        radius: width / 2
                        color: index % 3 === 0 ? Theme.m3Tertiary : Theme.m3Primary
                        opacity: 0.5
                    }
                }
            }
        }

        Repeater { model: root.specs; delegate: Specification {} }

        Text {
            visible: root.drives.length > 0
            text: "Physical disks"
            color: Theme.m3Primary
            font.family: Theme.font
            font.weight: Theme.weightSemibold
        }
        Repeater { model: root.drives; delegate: Specification {} }

        Text {
            visible: root.displays.length > 0
            text: "Displays"
            color: Theme.m3Primary
            font.family: Theme.font
            font.weight: Theme.weightSemibold
        }
        Repeater { model: root.displays; delegate: Specification {} }

        Text {
            Layout.alignment: Qt.AlignHCenter
            visible: !root.specs.length && !root.drives.length && !root.displays.length
            text: root.unavailable
            color: Theme.m3OnSurfaceVariant
            font.family: Theme.font
            font.pixelSize: Theme.bodySize
        }
    }

    component Specification: SettingRow {
        required property var modelData
        Layout.fillWidth: true
        title: modelData.label
        contentWidth: 0
        description: modelData.value
    }
}
