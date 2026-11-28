pragma ComponentBehavior: Bound
import "../.."
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import QtQuick.Shapes

Flickable {
    id: root

    property string logo: ""
    property var facts: ({})
    property var drives: []
    property var mounts: []
    property var detectedDisplays: []
    property Item activeTrack: null
    readonly property int activeRing: activeTrack?.index ?? 0
    readonly property var monitors: Hyprland.monitors.values
    readonly property var battery: UPower.displayDevice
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
    readonly property string systemName: facts.OS?.[0]?.value || "Device"
    readonly property var rings: [
        { title: "Hardware", entries: [
            { id: "CPU", label: "CPUs", glyph: "\uf2db" },
            { id: "GPU", label: "GPUs", glyph: "\uf26c" },
            { id: "Memory", label: "Memory", glyph: String.fromCodePoint(0xF035C) },
            { id: "Disks", label: "Disks", glyph: "\uf0a0" },
            { id: "Host", label: "Computer", glyph: "\uf109" }
        ] },
        { title: "Software", entries: [
            { id: "OS", label: "Operating system", glyph: "\uf17c" },
            { id: "Kernel", label: "Kernel", glyph: "\uf085" },
            { id: "Desktop", label: "Desktop session", glyph: "\uf2d0" },
            { id: "Shell", label: "Shell", glyph: "\uf120" },
            { id: "Packages", label: "Packages", glyph: "\uf1b3" }
        ] },
        { title: "System", entries: [
            { id: "Displays", label: "Displays", glyph: "\uf108" },
            { id: "Mounts", label: "Mounted volumes", glyph: "\uf07c" },
            { id: "Uptime", label: "Uptime", glyph: "\uf017" },
            { id: "Battery", label: "Battery", glyph: "\uf240" }
        ] }
    ]
    readonly property var selectedOption: activeTrack?.selectedOption ?? rings[activeRing].entries[0]
    readonly property var currentRows: rowsFor(selectedOption.id)

    function ringColor(index) {
        return index === 0 ? Theme.m3Primary : index === 1 ? Theme.m3Tertiary : Theme.m3Secondary;
    }

    function rowsFor(id) {
        switch (id) {
        case "Disks":
            return drives;
        case "Displays":
            return displays;
        case "Mounts":
            return (facts.Mounts || []).filter(row => !mounts.some(mount => mount.label === row.label)).concat(mounts);
        case "Battery":
            return battery?.isPresent ? [{
                label: "Charge", value: Math.round(battery.percentage * 100) + "%"
                    + (battery.state === UPowerDeviceState.Charging ? " · Charging" : "")
            }] : [];
        default:
            return facts[id] || [];
        }
    }

    function copySummary() {
        const lines = [];
        for (const ring of rings) {
            for (const entry of ring.entries) {
                const rows = rowsFor(entry.id);
                if (rows.length)
                    lines.push(entry.label + "\n" + rows.map(row => row.label + ": " + row.value).join("\n"));
            }
        }
        Quickshell.execDetached(["wl-copy", lines.join("\n\n")]);
        Ui.showToast("Device details copied");
    }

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
            const result = {};
            const add = (group, label, value) => {
                if (value === undefined || value === null || value === "")
                    return;
                if (!result[group])
                    result[group] = [];
                result[group].push({ label, value: String(value) });
            };
            for (const entry of JSON.parse(text)) {
                const data = entry.result;
                if (!data)
                    continue;
                switch (entry.type) {
                case "OS":
                    add("OS", "Distribution", data.prettyName || data.name);
                    add("OS", "Version", data.version || data.versionID);
                    break;
                case "Host":
                    add("Host", "Model", data.name || data.family);
                    add("Host", "Manufacturer", data.vendor);
                    break;
                case "Kernel":
                    add("Kernel", "Release", [data.name, data.release].filter(Boolean).join(" "));
                    add("Kernel", "Architecture", data.architecture);
                    break;
                case "CPU":
                    add("CPU", "Processor", data.cpu);
                    add("CPU", "Cores and threads", [data.cores?.physical > 0 ? data.cores.physical + " cores" : "",
                        data.cores?.logical > 0 ? data.cores.logical + " threads" : ""].filter(Boolean).join(" · "));
                    if (data.frequency?.max > 0)
                        add("CPU", "Maximum frequency", (data.frequency.max / 1000).toFixed(2) + " GHz");
                    if (data.packages > 1)
                        add("CPU", "Packages", data.packages);
                    break;
                case "GPU":
                    data.forEach((gpu, index) => {
                        add("GPU", data.length > 1 ? "GPU " + (index + 1) : "GPU",
                            [gpu.name, gpu.memory?.dedicated?.total > 0 ? gib(gpu.memory.dedicated.total) : "", gpu.driver]
                                .filter(Boolean).join(" · "));
                    });
                    break;
                case "Memory":
                    if (data.total > 0) {
                        add("Memory", "Installed", gib(data.total));
                        add("Memory", "Used", gib(data.used));
                        add("Memory", "Available", gib(Math.max(0, data.total - data.used)));
                    }
                    break;
                case "Disk": {
                    const regularSources = new Set(data.filter(disk => !disk.volumeType?.includes("Subvolume"))
                        .map(disk => disk.mountFrom).filter(Boolean));
                    for (const disk of data) {
                        if (disk.volumeType?.includes("Subvolume") && regularSources.has(disk.mountFrom)
                                && !disk.mountpoint.startsWith("/mnt/"))
                            continue;
                        if (disk.bytes?.total > 0) {
                            add("Mounts", disk.mountpoint,
                                [disk.filesystem, gib(disk.bytes.free) + " free", gib(disk.bytes.total) + " total"].join(" · "));
                        }
                    }
                    break;
                }
                case "Display":
                    root.detectedDisplays = data.map(display => ({ label: display.name || "Display", value: displayMode(display.output) }));
                    break;
                case "WM":
                    add("Desktop", "Compositor", [data.prettyName, data.version].filter(Boolean).join(" "));
                    add("Desktop", "Window system", data.protocolName);
                    break;
                case "DE":
                    add("Desktop", "Desktop environment", [data.prettyName, data.version].filter(Boolean).join(" "));
                    break;
                case "Shell": {
                    const shell = Quickshell.env("SHELL").split("/").pop();
                    const detected = data.prettyName || data.exeName;
                    add("Shell", "Login shell", [shell || detected, !shell || shell === data.exeName ? data.version : ""]
                        .filter(Boolean).join(" "));
                    break;
                }
                case "Packages":
                    for (const [key, label] of Object.entries({ all: "Total", pacman: "Pacman", flatpakSystem: "Flatpak (system)",
                            flatpakUser: "Flatpak (user)", dpkg: "dpkg", rpm: "RPM", nixDefault: "Nix", apk: "APK" })) {
                        if (data[key] > 0)
                            add("Packages", label, data[key]);
                    }
                    break;
                case "Uptime": {
                    const minutes = Math.max(0, Math.floor(data.uptime / 60000));
                    const parts = [Math.floor(minutes / 1440), Math.floor(minutes / 60) % 24, minutes % 60];
                    add("Uptime", "Up since boot", parts.map((number, index) => number ? number + ["d", "h", "m"][index] : "")
                        .filter(Boolean).join(" ") || "Less than a minute");
                    break;
                }
                }
            }
            root.facts = result;
        } catch (error) {
            root.facts = {};
        }
    }

    Process {
        running: true
        command: ["fastfetch", "--config", "none", "--pipe", "true", "--structure", "None"]
        stdout: StdioCollector { onStreamFinished: root.logo = text.replace(/\s+$/, "") }
    }

    Process {
        id: deviceScan
        running: true
        command: ["fastfetch", "--config", "none", "--structure",
            "OS:Host:Kernel:CPU:GPU:Memory:Disk:Display:WM:DE:Shell:Packages:Uptime", "--format", "json"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) root.readSpecs(text) }
    }

    Process {
        id: diskScan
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
        id: mountScan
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
                            label: mount.target,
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

    GridLayout {
        id: details

        width: root.contentWidth
        readonly property bool sideBySide: width >= 650
        columns: sideBySide ? 2 : 1
        columnSpacing: Theme.gap
        rowSpacing: Theme.gap

        GlassCard {
            id: ringCard

            Layout.fillWidth: true
            Layout.preferredWidth: details.sideBySide ? 448 : details.width
            Layout.alignment: Qt.AlignTop
            implicitHeight: ringLayout.implicitHeight + 2 * Theme.spaceSmall
            color: Theme.m3SurfaceLow
            borderWidth: 1
            borderColor: Theme.m3OutlineVariant
            radius: Theme.radiusPanel

            ColumnLayout {
                id: ringLayout

                anchors { top: parent.top; left: parent.left; right: parent.right; margins: Theme.spaceSmall }
                spacing: Theme.spaceSmall

                Item {
                    id: diagram

                    Layout.fillWidth: true
                    Layout.preferredHeight: Util.clamp(width * 0.88, 220, 390)
                    readonly property real outerRadius: Math.max(1, width / 2 - Theme.spaceLarge)
                    readonly property real outerDepth: outerRadius * 0.22
                    readonly property real centerY: (height - labelSpace) / 2
                    readonly property real nodeSize: Util.clamp(width * 0.066, 18, 29)
                    readonly property real labelSpace: systemTitle.implicitHeight + Theme.gap

                    function ringAt(point) {
                        if (root.activeTrack?.nodeAt(point))
                            return root.activeTrack;
                        let nearest = null;
                        let distance = Math.max(12, nodeSize / 2);
                        for (let index = 0; index < ringItems.count; index++) {
                            const ring = ringItems.itemAt(index);
                            const nextDistance = ring?.distanceTo(point) ?? Infinity;
                            if (nextDistance < distance) {
                                nearest = ring;
                                distance = nextDistance;
                            }
                        }
                        return nearest;
                    }

                    Item {
                        id: artwork
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: diagram.centerY - height / 2
                        width: Math.min(292, diagram.width * 0.78)
                        height: mark.implicitHeight
                        z: 1
                        visible: root.logo !== ""
                        readonly property var rows: root.logo.split("\n")
                        readonly property int columns: Math.max(...rows.map(row => row.length))
                        readonly property real lineHeight: logoMetrics.lineSpacing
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
                            font.pixelSize: {
                                const widthLimit = artwork.width / (Math.max(1, artwork.columns) * 0.62);
                                const heightLimit = (diagram.height - diagram.labelSpace - 2 * Theme.gap)
                                    / (artwork.rows.length * fontReference.lineSpacing / fontReference.font.pixelSize);
                                return Math.max(3, Math.min(15, Math.floor(Math.min(widthLimit, heightLimit))));
                            }
                            color: Theme.m3Primary
                        }

                        FontMetrics {
                            id: fontReference
                            font.family: Theme.monoFont
                            font.pixelSize: 100
                        }
                        FontMetrics { id: logoMetrics; font: mark.font }
                        TextMetrics { id: cell; font: mark.font; text: "M" }

                        Item {
                            anchors.centerIn: parent
                            width: artwork.columns * cell.advanceWidth
                            height: mark.implicitHeight

                            Shape {
                                anchors.fill: parent
                                preferredRendererType: Shape.CurveRenderer

                                ShapePath {
                                    fillColor: ringCard.color
                                    strokeWidth: -1
                                    PathPolyline {
                                        path: {
                                            const left = [];
                                            const right = [];
                                            for (let index = 0; index < artwork.rows.length; index++) {
                                                const row = artwork.rows[index];
                                                const start = row.search(/\S/);
                                                if (start < 0)
                                                    continue;
                                                const end = row.replace(/\s+$/, "").length;
                                                const y = (index + 0.5) * artwork.lineHeight;
                                                left.push(Qt.point(start * cell.advanceWidth - 3, y));
                                                right.push(Qt.point(end * cell.advanceWidth + 3, y));
                                            }
                                            return left.length ? left.concat(right.reverse(), left[0]) : [];
                                        }
                                    }
                                }
                            }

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
                        id: systemTitle
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: artwork.y + artwork.height + Theme.gap
                        width: artwork.width
                        text: root.systemName
                        textFormat: Text.PlainText
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        color: Theme.m3OnSurface
                        font.family: Theme.font
                        font.weight: Theme.weightMedium
                        font.pixelSize: diagram.width >= 290 ? Theme.titleSize : Theme.labelSize
                    }

                    Repeater {
                        id: ringItems
                        model: root.rings
                        onItemAdded: (index, item) => {
                            if (index === 0 && !root.activeTrack)
                                root.activeTrack = item;
                        }
                        delegate: DeviceRing {
                            anchors.fill: parent
                            radius: diagram.outerRadius * (1 - 0.175 * index)
                            verticalRadius: diagram.outerDepth * (1 - 0.29 * index)
                            centerY: diagram.centerY
                            nodeSize: diagram.nodeSize
                            z: selected ? 3 : 2
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceXSmall

                    Repeater {
                        model: root.rings
                        delegate: CanvasButton {
                            required property int index
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            text: modelData.title
                            leftPadding: Theme.spaceXSmall
                            rightPadding: Theme.spaceXSmall
                            checked: root.activeRing === index
                            onClicked: root.activeTrack = ringItems.itemAt(index)
                        }
                    }
                }
            }
        }

        GlassCard {
            id: factCard

            Layout.fillWidth: true
            Layout.preferredWidth: details.sideBySide ? 370 : details.width
            Layout.alignment: Qt.AlignTop
            implicitHeight: Math.max(details.sideBySide ? ringCard.implicitHeight : 0,
                factLayout.implicitHeight + 2 * Theme.spaceMedium)
            color: Theme.m3SurfaceLow
            borderWidth: 1
            borderColor: Theme.m3OutlineVariant
            radius: Theme.radiusPanel

            ColumnLayout {
                id: factLayout
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: Theme.spaceMedium }
                spacing: Theme.spaceSmall

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: root.rings[root.activeRing].title
                        color: root.ringColor(root.activeRing)
                        font.family: Theme.font
                        font.pixelSize: Theme.labelSize
                        font.weight: Theme.weightSemibold
                    }

                    Item { Layout.fillWidth: true }

                    CanvasButton {
                        glyph: "\uf0c5"
                        tonal: true
                        Accessible.name: "Copy device details"
                        Controls.ToolTip.visible: hovered
                        Controls.ToolTip.text: "Copy device details"
                        onClicked: root.copySummary()
                    }
                }

                ColumnLayout {
                    id: selectedFacts

                    Layout.fillWidth: true
                    spacing: Theme.gap
                    readonly property string shownId: root.selectedOption.id
                    onShownIdChanged: if (!Config.reduceMotion) reveal.restart()
                    transform: Translate { id: factOffset }

                    NumberAnimation {
                        id: reveal
                        target: factOffset
                        property: "y"
                        from: 5
                        to: 0
                        duration: Motion.fast
                        easing.type: Motion.easeOut
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.selectedOption.label
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        color: Theme.m3OnSurface
                        font.family: Theme.font
                        font.pixelSize: Theme.headlineSize
                        font.weight: Theme.weightSemibold
                    }

                    Repeater { model: root.currentRows; delegate: Specification {} }

                    Text {
                        Layout.fillWidth: true
                        visible: root.currentRows.length === 0
                        text: deviceScan.running || diskScan.running || mountScan.running ? "Reading device details…"
                            : root.selectedOption.id === "Battery" ? "No battery detected" : "No details available"
                        color: Theme.m3OnSurfaceVariant
                        font.family: Theme.font
                        font.pixelSize: Theme.bodySize
                        wrapMode: Text.Wrap
                    }
                }
            }
        }
    }

    component DeviceRing: Item {
        id: track

        required property int index
        required property var modelData
        required property real radius
        required property real verticalRadius
        required property real centerY
        required property real nodeSize
        readonly property real verticalScale: verticalRadius / radius
        readonly property var entries: modelData.entries
        readonly property int count: entries.length
        readonly property real increment: 2 * Math.PI / count
        readonly property bool selected: root.activeRing === index
        readonly property color accent: root.ringColor(index)
        readonly property int selectedIndex: wrapped(Math.round(spring.tracking ? spring.position.x : restingIndex))
        readonly property var selectedOption: entries[selectedIndex]
        property real restingIndex: 0
        property real lastAngle: 0
        property bool hasAngle: false
        containmentMask: QtObject {
            function contains(point: point): bool {
                return diagram.ringAt(point) === track;
            }
        }

        function wrapped(value) {
            return (value % count + count) % count;
        }

        function select(index) {
            const nearest = Math.round(spring.position.x);
            restingIndex = nearest + wrapped(index - nearest + Math.floor(count / 2)) - Math.floor(count / 2);
            spring.target = Qt.vector4d(restingIndex, 0, 0, 0);
            root.activeTrack = track;
        }

        function unproject(point) {
            return Qt.point(point.x - width / 2, (point.y - centerY) / verticalScale);
        }

        function distanceTo(point) {
            const offset = unproject(point);
            const distance = Math.hypot(offset.x, offset.y);
            const projection = Math.hypot(offset.x, offset.y / verticalScale);
            return projection > 0 ? Math.abs(radius - distance) * distance / projection : verticalRadius;
        }

        function nodeAt(point) {
            for (let index = 0; index < nodes.count; index++) {
                const node = nodes.itemAt(index);
                if (node?.visible && Math.hypot(point.x - node.x - node.width / 2,
                        point.y - node.y - node.height / 2) <= node.width * node.scale / 2)
                    return node;
            }
            return null;
        }

        function beginDrag(point) {
            const offset = unproject(point);
            lastAngle = Math.atan2(offset.y, offset.x);
            hasAngle = true;
            spring.target = spring.position;
            spring.tracking = true;
            root.activeTrack = track;
        }

        function updateDrag(point) {
            const offset = unproject(point);
            const angle = Math.atan2(offset.y, offset.x);
            if (Math.hypot(offset.x, offset.y) < radius / 3) {
                hasAngle = false;
                return;
            }
            if (hasAngle) {
                const delta = angle - lastAngle;
                const position = spring.position.x - Math.atan2(Math.sin(delta), Math.cos(delta)) / increment;
                spring.target = Qt.vector4d(position, 0, 0, 0);
            }
            lastAngle = angle;
            hasAngle = true;
        }

        function finishDrag(commit) {
            if (commit)
                restingIndex = Math.round(spring.position.x);
            hasAngle = false;
            spring.tracking = false;
            spring.target = Qt.vector4d(restingIndex, 0, 0, 0);
            spring.carryVelocity(Qt.vector4d(0, 0, 0, 0));
        }

        MotionSpring {
            id: spring

            response: 0.66
            tolerance: 0.008
        }

        Shape {
            parent: diagram
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: "transparent"
                strokeWidth: 1
                strokeColor: Qt.alpha(track.accent, track.selected ? 0.42 : 0.23)
                Behavior on strokeColor { ColorAnimation { duration: Motion.fast } }

                PathAngleArc {
                    centerX: track.width / 2
                    centerY: track.centerY
                    radiusX: track.radius
                    radiusY: track.verticalRadius
                    startAngle: 0
                    sweepAngle: -180
                }
            }
        }

        Shape {
            parent: diagram
            anchors.fill: parent
            z: 1.5
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: "transparent"
                strokeWidth: track.selected ? 2 : 1
                strokeColor: Qt.alpha(track.accent, track.selected ? 0.66 : 0.38)
                Behavior on strokeColor { ColorAnimation { duration: Motion.fast } }

                PathAngleArc {
                    centerX: track.width / 2
                    centerY: track.centerY
                    radiusX: track.radius
                    radiusY: track.verticalRadius
                    startAngle: 0
                    sweepAngle: 180
                }
            }
        }

        Rectangle {
            visible: !track.selected
            x: (track.width - width) / 2
            y: track.centerY + track.verticalRadius - height / 2
            width: 5
            height: width
            radius: width / 2
            color: track.accent
            opacity: 0.6
        }

        DragHandler {
            id: drag

            target: null
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.ClosedHandCursor
            onGrabChanged: (transition, point) => {
                if (transition === PointerDevice.GrabExclusive) {
                    track.beginDrag(centroid.pressPosition);
                    track.updateDrag(centroid.position);
                } else if (transition === PointerDevice.UngrabExclusive || transition === PointerDevice.CancelGrabExclusive) {
                    track.finishDrag(transition === PointerDevice.UngrabExclusive);
                }
            }
            onActiveTranslationChanged: if (spring.tracking) track.updateDrag(centroid.position)
        }

        HoverHandler { cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor }

        Repeater {
            id: nodes
            model: track.entries
            delegate: Controls.AbstractButton {
                id: node

                required property int index
                required property var modelData
                readonly property bool current: track.selectedIndex === index
                readonly property real angle: (index - spring.position.x) * track.increment + Math.PI / 2
                readonly property real depth: (1 - Math.sin(angle)) / 2
                visible: track.selected
                opacity: 1 - 0.56 * depth
                scale: 1 - 0.20 * depth
                z: 1 - depth
                width: track.nodeSize
                height: width
                x: track.width / 2 + track.radius * Math.cos(angle) - width / 2
                y: track.centerY + track.verticalRadius * Math.sin(angle) - height / 2
                hoverEnabled: true
                text: modelData.label
                Accessible.name: track.modelData.title + ", " + text
                Accessible.selected: current
                Controls.ToolTip.visible: hovered && !drag.active
                Controls.ToolTip.text: text

                onClicked: track.select(index)
                Keys.onLeftPressed: track.select(track.selectedIndex - 1)
                Keys.onRightPressed: track.select(track.selectedIndex + 1)

                padding: 0
                contentItem: Item {
                    TextMetrics {
                        id: glyphMetrics
                        font: glyph.font
                        text: glyph.text
                    }

                    Text {
                        id: glyph
                        readonly property rect ink: glyphMetrics.tightBoundingRect
                        text: node.modelData.glyph
                        color: node.current && track.selected ? Theme.m3OnSurface : track.accent
                        font.family: Theme.iconFont
                        font.pixelSize: Math.max(8, node.width * 0.42)
                        x: (parent.width - ink.width) / 2 - ink.x
                        y: (parent.height - ink.height) / 2 - ink.y - baselineOffset
                    }
                }

                background: Rectangle {
                    radius: width / 2
                    color: node.current && track.selected
                        ? Qt.tint(Theme.m3SurfaceHigh, Qt.alpha(track.accent, 0.34))
                        : node.hovered ? Theme.m3SurfaceHighest : Theme.m3SurfaceHigh
                    border.width: node.current || node.visualFocus ? 1 : 0
                    border.color: track.accent
                    antialiasing: true
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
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
            text: fact.modelData.label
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
