pragma ComponentBehavior: Bound
import "../.."
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import "DeviceRelief.js" as Relief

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
                    objectName: "deviceOrbit"
                    clip: true
                    readonly property real centerY: (height - labelSpace) / 2
                    readonly property real nodeSize: Util.clamp(width * 0.066, 18, 29)
                    readonly property real labelSpace: systemTitle.implicitHeight + Theme.gap
                    readonly property real entryPitch: Math.asin(0.22)
                    property real yaw: 0
                    property real pitch: entryPitch
                    property real zoomTarget: 1
                    readonly property real magnification: zoomSpring.ready ? zoomSpring.position.x : 1
                    readonly property bool adjusted: Math.abs(yaw) > 0.01 || Math.abs(pitch - entryPitch) > 0.01
                        || Math.abs(zoomTarget - 1) > 0.001 || Math.abs(magnification - 1) > 0.001
                    readonly property var rows: root.logo.split("\n").map(row => Array.from(row))
                    readonly property int columns: Math.max(1, ...rows.map(row => row.length))
                    readonly property real logoWidth: Math.min(292, width * 0.78)
                    readonly property int logoSize: {
                        const widthLimit = logoWidth / (columns * 0.62);
                        const heightLimit = (height - labelSpace - 2 * Theme.gap)
                            / (rows.length * fontReference.lineSpacing / fontReference.font.pixelSize);
                        return Math.max(3, Math.min(15, Math.floor(Math.min(widthLimit, heightLimit))));
                    }
                    readonly property var logoRelief: Relief.relief(rows, columns, cell.advanceWidth, logoMetrics.lineSpacing)
                    readonly property real room: Math.max(1, Math.min(centerY, viewport.height - centerY, width / 2))
                    readonly property real ringRadius: Math.max(outerRadius, logoRelief.radius + nodeSize * 0.55)
                    readonly property real cameraDistance: (ringRadius + nodeSize) * 8
                    readonly property real frameScale: {
                        const extent = ringRadius + nodeSize * 0.65;
                        const projectedExtent = extent * cameraDistance / Math.sqrt(cameraDistance ** 2 - extent ** 2);
                        return Math.min(1, room / projectedExtent);
                    }
                    readonly property var camera: Relief.camera(yaw, pitch, scene.width / 2, centerY / frameScale, cameraDistance)
                    readonly property var buffer: Relief.buffer(scene.width, scene.height,
                        Math.max(1, cell.advanceWidth), Math.max(1, logoMetrics.lineSpacing),
                        scene.width / 2, centerY / frameScale, columns, rows.length)
                    readonly property color primary: Theme.m3Primary
                    readonly property color shadow: Qt.tint(Theme.m3Primary, Qt.alpha(Theme.m3Tertiary, 0.5))

                    readonly property bool moving: visible && !Config.reduceMotion && root.logo !== ""
                    property real phase: 0
                    property int projectionRevision: 0

                    onCameraChanged: scheduleProjection()
                    onLogoReliefChanged: scheduleProjection()
                    onBufferChanged: scheduleProjection()
                    onPrimaryChanged: glyphs.requestPaint()
                    onShadowChanged: glyphs.requestPaint()
                    onMovingChanged: glyphs.requestPaint()
                    onPhaseChanged: glyphs.requestPaint()
                    Component.onCompleted: scheduleProjection()

                    function scheduleProjection() {
                        Qt.callLater(updateProjection);
                    }

                    function updateProjection() {
                        Relief.rasterize(buffer, camera, logoRelief.points);
                        projectionRevision++;
                        glyphs.requestPaint();
                        paintRings();
                    }

                    function paintRings() {
                        for (let i = 0; i < orbitLayers.count; i++)
                            orbitLayers.itemAt(i)?.requestPaint();
                    }

                    NumberAnimation on phase {
                        running: diagram.moving
                        from: 0
                        to: 2 * Math.PI
                        duration: 21000
                        loops: Animation.Infinite
                    }

                    function resetView() {
                        zoomTarget = 1;
                        if (Config.reduceMotion) {
                            yaw = 0;
                            pitch = entryPitch;
                        } else {
                            reset.restart();
                        }
                    }

                    MotionSpring {
                        id: zoomSpring
                        target: Qt.vector4d(diagram.zoomTarget, 0, 0, 0)
                        response: 0.32
                        tolerance: 0.001
                    }

                    ParallelAnimation {
                        id: reset
                        NumberAnimation {
                            target: diagram
                            property: "yaw"
                            to: 0
                            duration: Motion.slower
                            easing.type: Easing.InOutSine
                        }
                        NumberAnimation {
                            target: diagram
                            property: "pitch"
                            to: diagram.entryPitch
                            duration: Motion.slower
                            easing.type: Easing.InOutSine
                        }
                    }

                    FontMetrics { id: fontReference; font.family: Theme.monoFont; font.pixelSize: 100 }
                    FontMetrics { id: logoMetrics; font: cell.font }
                    TextMetrics {
                        id: cell
                        font.family: Theme.monoFont
                        font.pixelSize: diagram.logoSize
                        text: "M"
                    }

                    Item {
                        id: viewport
                        width: parent.width
                        height: Math.max(0, Math.min(parent.height, systemTitle.y - Theme.gap / 2))
                        clip: true

                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            orientation: Qt.Vertical
                            onWheel: event => {
                                const steps = event.pixelDelta.y ? event.pixelDelta.y / 80 : event.angleDelta.y / 120;
                                if (steps === 0) {
                                    event.accepted = false;
                                    return;
                                }
                                diagram.zoomTarget = Util.clamp(diagram.zoomTarget * Math.pow(1.12, steps), 0.55, 1.6);
                                event.accepted = true;
                            }
                        }

                        HoverHandler { cursorShape: orbitDrag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor }
                        DragHandler {
                            id: orbitDrag
                            target: null
                            acceptedButtons: Qt.LeftButton
                            cursorShape: Qt.ClosedHandCursor
                            property real startYaw
                            property real startPitch

                            onActiveChanged: {
                                if (active) {
                                    reset.stop();
                                    startYaw = diagram.yaw;
                                    startPitch = diagram.pitch;
                                }
                            }
                            onActiveTranslationChanged: {
                                if (!active)
                                    return;
                                const angle = startYaw + activeTranslation.x * 0.009;
                                diagram.yaw = Math.atan2(Math.sin(angle), Math.cos(angle));
                                diagram.pitch = Util.clamp(startPitch + activeTranslation.y * 0.009, -Math.PI / 2, Math.PI / 2);
                            }
                        }

                        Item {
                            id: scene

                            width: viewport.width / diagram.frameScale
                            height: viewport.height / diagram.frameScale
                            x: viewport.width / 2 - diagram.camera.x
                            y: diagram.centerY - diagram.camera.y

                            // Frame the full scene before applying user zoom.
                            transform: Scale {
                                origin.x: diagram.camera.x
                                origin.y: diagram.camera.y
                                xScale: diagram.frameScale * diagram.magnification
                                yScale: xScale
                            }

                            Repeater {
                                id: orbitLayers
                                model: [false, true]

                                delegate: Canvas {
                                    required property bool modelData
                                    anchors.fill: parent
                                    z: modelData ? 2 : 0

                                    onAvailableChanged: if (available) requestPaint()
                                    onPaint: {
                                        const context = getContext("2d");
                                        context.clearRect(0, 0, width, height);
                                        if (diagram.projectionRevision === 0)
                                            return;
                                        for (let i = 0; i < ringItems.count; i++) {
                                            if (i !== root.activeRing)
                                                ringItems.itemAt(i)?.paintOrbit(context, diagram.camera, diagram.buffer, modelData);
                                        }
                                        root.activeTrack?.paintOrbit(context, diagram.camera, diagram.buffer, modelData);
                                    }
                                }
                            }

                            Canvas {
                                id: glyphs
                                anchors.fill: parent
                                z: 1
                                layer.enabled: root.logo !== "" && GraphicsInfo.api !== GraphicsInfo.Software
                                layer.effect: ArtworkBloom {}

                                onAvailableChanged: if (available) requestPaint()
                                onPaint: {
                                    const context = getContext("2d");
                                    context.clearRect(0, 0, width, height);
                                    if (diagram.projectionRevision === 0)
                                        return;
                                    Relief.paintLogo(context, diagram.buffer, diagram.logoSize, cell.font.family,
                                        diagram.primary, diagram.shadow, diagram.phase, diagram.moving);
                                }
                            }

                            Repeater {
                                id: ringItems
                                model: root.rings
                                onItemAdded: (index, item) => {
                                    if (index === 0 && !root.activeTrack)
                                        root.activeTrack = item;
                                    diagram.paintRings();
                                }
                                delegate: DeviceRing {
                                    anchors.fill: parent
                                    radius: diagram.ringRadius
                                    nodeSize: diagram.nodeSize
                                    z: selected ? 3 : 2
                                }
                            }
                        }
                    }

                    Text {
                        id: systemTitle
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: diagram.centerY + diagram.rows.length * logoMetrics.lineSpacing / 2 + Theme.gap
                        width: diagram.logoWidth
                        z: 4
                        text: root.systemName
                        textFormat: Text.PlainText
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        color: Theme.m3OnSurface
                        font.family: Theme.font
                        font.weight: Theme.weightMedium
                        font.pixelSize: diagram.width >= 290 ? Theme.titleSize : Theme.labelSize
                    }

                    CanvasButton {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        z: 5
                        opacity: diagram.adjusted ? 1 : 0
                        visible: opacity > 0
                        enabled: diagram.adjusted
                        glyph: "\uf2ea"
                        Accessible.name: "Reset camera"
                        Controls.ToolTip.visible: hovered
                        Controls.ToolTip.text: "Reset camera"
                        onClicked: diagram.resetView()
                        Behavior on opacity { NumberAnimation { duration: Config.reduceMotion ? 0 : Motion.fast } }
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
                            Keys.onLeftPressed: ringItems.itemAt(index)?.step(-1)
                            Keys.onRightPressed: ringItems.itemAt(index)?.step(1)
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
                        from: 7
                        to: 0
                        duration: Motion.normal
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Motion.quickOut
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
        required property real nodeSize
        readonly property var entries: modelData.entries
        readonly property int count: entries.length
        readonly property real increment: 2 * Math.PI / count
        readonly property bool selected: root.activeRing === index
        readonly property color accent: root.ringColor(index)
        readonly property real lean: Math.PI / 6
        readonly property var plane: Relief.orbitPlane(index === 0 ? lean : -lean,
            spin + (index === 1 ? lean : -lean), index === 1 ? -lean : lean)
        readonly property int selectedIndex: wrapped(restingIndex)
        readonly property var selectedOption: entries[selectedIndex]
        property int restingIndex: 0
        property real activation: selected ? 1 : 0
        readonly property color orbitInk: Qt.tint(Theme.m3OnSurfaceVariant, Qt.alpha(accent, activation))
        readonly property color frontColor: Qt.alpha(orbitInk, 0.36 + 0.30 * activation)
        readonly property color rearColor: Qt.alpha(orbitInk, 0.15 + 0.51 * activation)

        property real spin: 0

        onSpinChanged: diagram.paintRings()
        onFrontColorChanged: diagram.paintRings()
        onRearColorChanged: diagram.paintRings()
        Behavior on activation {
            NumberAnimation {
                duration: Config.reduceMotion ? 0 : Motion.slow
                easing.type: Easing.InOutSine
            }
        }

        NumberAnimation on spin {
            running: track.visible && !Config.reduceMotion
            from: 0
            to: track.index === 1 ? -2 * Math.PI : 2 * Math.PI
            duration: [68000, 91000, 113000][track.index]
            loops: Animation.Infinite
        }

        function paintOrbit(context, camera, buffer, foreground) {
            Relief.paintOrbit(context, buffer, camera, radius, plane, frontColor, rearColor, activation, foreground);
        }

        function wrapped(value) {
            return (value % count + count) % count;
        }

        function select(index) {
            const nearest = Math.round(spring.position.x);
            restingIndex = nearest + wrapped(index - nearest + Math.floor(count / 2)) - Math.floor(count / 2);
            root.activeTrack = track;
        }

        function step(amount) {
            select(selectedIndex + amount);
        }

        MotionSpring {
            id: spring

            target: Qt.vector4d(track.restingIndex + (track.selected ? 0 : track.index % 2 ? -0.30 : 0.30), 0, 0, 0)
            response: 0.52
            tolerance: 0.008
        }

        Repeater {
            id: nodes
            model: track.entries
            delegate: Controls.AbstractButton {
                id: node

                required property int index
                required property var modelData
                readonly property bool current: track.selectedIndex === index
                readonly property real angle: (index - spring.position.x) * track.increment + Math.PI / 2
                readonly property var projected: Relief.orbit(diagram.camera, track.radius, track.plane, angle)
                readonly property real depth: Util.clamp(0.5 + projected.depth / (2 * diagram.outerRadius), 0, 1)
                readonly property bool behindLogo: diagram.projectionRevision > 0 && Relief.hidden(diagram.buffer, projected, track.nodeSize / 2)
                property real hoverAmount: (hovered || visualFocus) && !orbitDrag.active ? 1 : 0
                property real pressAmount: down ? 1 : 0
                property real selection: track.selected && current ? 1 : 0
                property real occlusion: behindLogo ? 0 : 1
                readonly property real ringScale: 0.51 + 0.49 * track.activation + 0.05 * selection
                readonly property real feedbackScale: 1 + (0.13 * hoverAmount - 0.16 * pressAmount) / ringScale
                readonly property color neutral: Qt.tint(Theme.m3SurfaceHigh, Qt.alpha(Theme.m3OnSurfaceVariant, 0.40))
                readonly property color activeFill: Qt.tint(Theme.m3SurfaceHigh,
                    Qt.alpha(track.accent, 0.34 * selection + 0.14 * hoverAmount))

                enabled: !behindLogo
                visible: occlusion > 0
                opacity: Util.clamp(1.10 - 0.60 * depth, 0, 1) * occlusion * (0.86 + 0.14 * track.activation)
                scale: projected.scale * (1 - 0.11 * depth) * ringScale
                z: 1 - depth + 0.1 * hoverAmount
                width: track.nodeSize
                height: width
                x: projected.x - width / 2
                y: projected.y - height / 2
                hoverEnabled: true
                focusPolicy: Qt.StrongFocus
                text: modelData.label
                Accessible.name: track.modelData.title + ", " + text
                Accessible.selected: track.selected && current
                Behavior on hoverAmount { NumberAnimation { duration: Config.reduceMotion ? 0 : Motion.fast; easing.type: Motion.easeOut } }
                Behavior on pressAmount {
                    NumberAnimation {
                        duration: Config.reduceMotion ? 0 : (node.down ? Motion.press : Motion.release)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Motion.quickOut
                    }
                }
                Behavior on selection { NumberAnimation { duration: Config.reduceMotion ? 0 : Motion.normal; easing.type: Motion.easeOut } }
                Behavior on occlusion { NumberAnimation { duration: Config.reduceMotion ? 0 : Motion.instant; easing.type: Easing.InOutSine } }
                Controls.ToolTip.visible: hovered && !orbitDrag.active
                Controls.ToolTip.text: text

                HoverHandler { cursorShape: orbitDrag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor }
                onClicked: track.select(index)
                Keys.onLeftPressed: track.step(-1)
                Keys.onRightPressed: track.step(1)

                padding: 0
                contentItem: Item {
                    scale: node.feedbackScale

                    TextMetrics {
                        id: glyphMetrics
                        font: glyph.font
                        text: glyph.text
                    }

                    Text {
                        id: glyph
                        readonly property rect ink: glyphMetrics.tightBoundingRect
                        text: node.modelData.glyph
                        opacity: track.activation
                        visible: opacity > 0
                        color: Qt.tint(track.accent, Qt.alpha(Theme.m3OnSurface, node.selection))
                        font.family: Theme.iconFont
                        font.pixelSize: Math.max(8, node.width * 0.42)
                        x: (parent.width - ink.width) / 2 - ink.x
                        y: (parent.height - ink.height) / 2 - ink.y - baselineOffset
                    }
                }

                background: Rectangle {
                    scale: node.feedbackScale
                    radius: width / 2
                    color: Qt.tint(Qt.tint(node.neutral, Qt.alpha(node.activeFill, track.activation)),
                        Qt.alpha(Theme.m3OnSurfaceVariant, 0.12 * node.hoverAmount))
                    border.width: 1
                    border.color: Qt.alpha(track.orbitInk,
                        Math.max(0.28 * (1 - track.activation), node.selection, 0.72 * node.hoverAmount))
                    antialiasing: true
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
