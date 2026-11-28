pragma ComponentBehavior: Bound
import "../.."
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import QtQuick.Shapes

Flickable {
    id: root

    property string logo: ""
    property var specs: []
    property var drives: []
    property var mounts: []
    property var detectedDisplays: []
    property int selectedSection: 0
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
    readonly property var host: specs.find(row => row.label === "PC")
    readonly property var os: specs.find(row => row.label === "Operating system")
    readonly property var kernel: specs.find(row => row.label === "Kernel")
    readonly property var storage: drives.concat(
        specs.filter(row => row.label.startsWith("Storage at ") && !mounts.some(mount => mount.label === row.label)),
        mounts)
    readonly property var sections: [
        { title: "Compute", glyph: "\uf2db", rows: specs.filter(row => row.label === "CPU" || row.label.startsWith("GPU") || row.label === "Memory") },
        { title: "Storage", glyph: "\uf0a0", rows: storage },
        { title: "Displays", glyph: "\uf108", rows: displays }
    ]

    function copySummary() {
        const rows = specs.filter(row => !row.label.startsWith("Storage at ")).concat(storage, displays);
        Quickshell.execDetached(["wl-copy", rows.map(row => row.label + ": " + row.value).join("\n")]);
        Ui.showToast("Device details copied");
    }

    function selectSection(index) {
        selectedSection = index;
        const card = sectionCards.itemAt(index);
        if (!interactive || !card)
            return;
        const bottom = sectionsGrid.y + card.y + card.height;
        const destination = Util.clamp(bottom - height, 0, contentHeight - height);
        if (destination > contentY) {
            revealSection.from = contentY;
            revealSection.to = destination;
            revealSection.restart();
        }
    }

    NumberAnimation {
        id: revealSection
        target: root
        property: "contentY"
        duration: Motion.normal
        easing.type: Motion.easeOut
    }

    onMovementStarted: revealSection.stop()
    clip: true
    contentWidth: Math.max(0, width - Theme.spaceSmall)
    contentHeight: details.implicitHeight
    interactive: contentHeight > height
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
                case "Disk": {
                    const regularSources = new Set(data.filter(disk => !disk.volumeType?.includes("Subvolume"))
                        .map(disk => disk.mountFrom).filter(Boolean));
                    for (const disk of data) {
                        if (disk.volumeType?.includes("Subvolume") && regularSources.has(disk.mountFrom)
                                && !disk.mountpoint.startsWith("/mnt/"))
                            continue;
                        if (disk.bytes?.total > 0)
                            rows.push({ label: "Storage at " + disk.mountpoint,
                                value: [disk.filesystem, gib(disk.bytes.free) + " free", gib(disk.bytes.total) + " total"].join(" · ") });
                    }
                    break;
                }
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

    Process {
        running: true
        command: ["timeout", "4", "findmnt", "--list", "--json", "--bytes", "--output", "TARGET,SOURCE,FSTYPE,SIZE,AVAIL"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const rows = JSON.parse(text).filesystems || [];
                    const targets = new Map();
                    for (const mount of rows) {
                        if (mount.target === "/mnt" || mount.target.startsWith("/mnt/"))
                            targets.set(mount.target, mount);
                    }
                    root.mounts = Array.from(targets.values()).sort((left, right) => left.target.localeCompare(right.target))
                        .map(mount => ({
                            label: "Storage at " + mount.target,
                            value: [mount.source.includes("dislocker") ? "BitLocker" : mount.fstype,
                                mount.avail !== null && mount.size > 0 ? root.gib(mount.avail) + " free" : "",
                                mount.size > 0 ? root.gib(mount.size) + " total" : ""].filter(Boolean).join(" · ")
                        }));
                } catch (error) {
                    root.mounts = [];
                }
            }
        }
    }

    ColumnLayout {
        id: details
        width: root.contentWidth
        spacing: Theme.gap

        GlassCard {
            id: hero
            Layout.fillWidth: true
            implicitHeight: orbit.height + 2 * Theme.spaceSmall
            color: Qt.tint(Theme.m3SurfaceLow, Qt.alpha(Theme.m3SecondaryContainer, 0.44))
            borderWidth: 1
            borderColor: Theme.m3OutlineVariant
            radius: Theme.radiusPanel

            Item {
                id: orbit
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: Theme.spaceSmall
                }
                height: Math.max(axisY + 30, identity.y + identity.implicitHeight + Theme.gap)
                readonly property real axisY: 166
                readonly property real radiusX: Math.max(1, Math.min(300, width / 2 - (width < 510 ? 30 : 68)))
                readonly property real radiusY: 122
                property real selectedPosition: sectionPosition(root.selectedSection)

                function sectionPosition(index) {
                    return 0.10 + 0.80 * index / Math.max(1, root.sections.length - 1);
                }

                function pointAt(position) {
                    const angle = Math.PI * position;
                    return Qt.point(width / 2 - radiusX * Math.cos(angle), axisY - radiusY * Math.sin(angle));
                }

                function moveSelection(from, step) {
                    for (let index = from + step; index >= 0 && index < orbitButtons.count; index += step) {
                        const button = orbitButtons.itemAt(index);
                        if (button?.enabled) {
                            root.selectSection(index);
                            button.forceActiveFocus();
                            return;
                        }
                    }
                }

                Behavior on selectedPosition {
                    enabled: !Config.reduceMotion
                    NumberAnimation { duration: Motion.slower; easing.type: Easing.OutCubic }
                }

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Qt.alpha(Theme.m3Primary, 0.22)
                        strokeWidth: 4
                        capStyle: ShapePath.RoundCap
                        PathAngleArc {
                            centerX: orbit.width / 2
                            centerY: orbit.axisY
                            radiusX: orbit.radiusX
                            radiusY: orbit.radiusY
                            startAngle: 180
                            sweepAngle: 180
                        }
                    }

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Theme.m3Primary
                        strokeWidth: 4
                        capStyle: ShapePath.RoundCap
                        PathAngleArc {
                            centerX: orbit.width / 2
                            centerY: orbit.axisY
                            radiusX: orbit.radiusX
                            radiusY: orbit.radiusY
                            startAngle: 180
                            sweepAngle: 180 * orbit.selectedPosition
                        }
                    }
                }

                Rectangle {
                    readonly property point point: orbit.pointAt(orbit.selectedPosition)
                    x: point.x - width / 2
                    y: point.y - height / 2
                    width: 13
                    height: width
                    radius: width / 2
                    color: Theme.m3Primary
                    border.width: 2
                    border.color: hero.color
                }

                ColumnLayout {
                    id: identity
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 2 * Theme.spaceLarge + Theme.gap
                    width: Math.max(1, Math.min(parent.width - 2 * Theme.spaceSmall, 450))
                    spacing: Theme.spaceXSmall

                    Item {
                        id: artwork
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: Math.min(196, orbit.width * 0.5)
                        Layout.preferredHeight: mark.implicitHeight + Theme.spaceSmall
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
                            lineHeightMode: Text.FixedHeight
                            lineHeight: font.pixelSize + 1
                            font.pixelSize: Math.min(10, Math.max(5, Math.floor((artwork.width - 10) / (artwork.columns * 0.62))))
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

                    Text {
                        Layout.fillWidth: true
                        text: root.os?.value || "Device"
                        textFormat: Text.PlainText
                        horizontalAlignment: Text.AlignHCenter
                        color: Theme.m3OnSurface
                        font.family: Theme.font
                        font.pixelSize: Theme.headlineSize
                        font.weight: Theme.weightSemibold
                        wrapMode: Text.Wrap
                    }

                    Text {
                        Layout.fillWidth: true
                        text: [root.host?.value, root.kernel?.value].filter(Boolean).join("  ·  ")
                        visible: text !== ""
                        textFormat: Text.PlainText
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        color: Theme.m3OnSurfaceVariant
                        font.family: Theme.font
                        font.pixelSize: Theme.labelSize
                    }
                }

                Repeater {
                    id: orbitButtons
                    model: root.sections
                    delegate: CanvasButton {
                        id: sectionButton
                        required property var modelData
                        required property int index
                        readonly property point point: orbit.pointAt(orbit.sectionPosition(index))
                        x: Math.max(0, Math.min(orbit.width - width, point.x - width / 2))
                        y: point.y - height - Theme.gap
                        height: Theme.controlHeight - Theme.spaceXSmall
                        glyph: modelData.glyph
                        text: orbit.width >= 510 ? modelData.title : ""
                        tonal: true
                        checked: root.selectedSection === index
                        enabled: modelData.rows.length > 0
                        Accessible.name: modelData.title
                        Accessible.selected: checked
                        Controls.ToolTip.visible: hovered && text === ""
                        Controls.ToolTip.text: modelData.title
                        onClicked: root.selectSection(index)
                        Keys.onLeftPressed: orbit.moveSelection(index, -1)
                        Keys.onRightPressed: orbit.moveSelection(index, 1)
                    }
                }

                CanvasButton {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: Theme.spaceXSmall
                    anchors.rightMargin: Theme.spaceXSmall
                    visible: root.specs.length > 0
                    glyph: "\uf0c5"
                    tonal: true
                    Accessible.name: "Copy device details"
                    Controls.ToolTip.visible: hovered
                    Controls.ToolTip.text: Accessible.name
                    onClicked: root.copySummary()
                }
            }
        }

        GridLayout {
            id: sectionsGrid
            Layout.fillWidth: true
            columns: width >= 695 ? 3 : width >= 490 ? 2 : 1
            columnSpacing: Theme.gap
            rowSpacing: Theme.gap

            Repeater {
                id: sectionCards
                model: root.sections
                delegate: GlassCard {
                    id: sectionCard
                    required property var modelData
                    required property int index
                    readonly property bool selected: root.selectedSection === index
                    visible: modelData.rows.length > 0
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.alignment: Qt.AlignTop
                    implicitHeight: sectionContent.implicitHeight + 2 * Theme.spaceMedium
                    borderWidth: 1
                    borderColor: selected ? Qt.alpha(Theme.m3Primary, 0.7) : Theme.m3OutlineVariant
                    color: selected ? Theme.m3SurfaceHigh : Theme.m3SurfaceLow
                    radius: Theme.radiusLg

                    Behavior on color { ColorAnimation { duration: Motion.normal } }
                    Behavior on borderColor { ColorAnimation { duration: Motion.normal } }

                    ColumnLayout {
                        id: sectionContent
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: Theme.spaceMedium
                        spacing: Theme.gap

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.gap
                            Text {
                                text: sectionCard.modelData.glyph
                                font.family: Theme.iconFont
                                font.pixelSize: Theme.bodySize
                                color: Theme.m3Primary
                            }
                            Text {
                                text: sectionCard.modelData.title
                                font.family: Theme.font
                                font.pixelSize: Theme.titleSize
                                font.weight: Theme.weightSemibold
                                color: Theme.m3OnSurface
                            }
                        }
                        Repeater { model: sectionCard.modelData.rows; delegate: Specification {} }
                    }
                }
            }
        }
    }

    component Specification: ColumnLayout {
        id: fact
        required property var modelData
        Layout.fillWidth: true
        spacing: 2

        Text {
            Layout.fillWidth: true
            text: fact.modelData.label.replace(/^Storage at /, "")
            textFormat: Text.PlainText
            color: Theme.m3OnSurface
            font.family: Theme.font
            font.pixelSize: Theme.labelSize
            font.weight: Theme.weightMedium
            wrapMode: Text.Wrap
        }

        Text {
            Layout.fillWidth: true
            text: fact.modelData.value
            textFormat: Text.PlainText
            color: Theme.m3OnSurfaceVariant
            font.family: Theme.font
            font.pixelSize: Theme.captionSize
            wrapMode: Text.Wrap
        }
    }
}
