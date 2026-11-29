import Quickshell
import "../.."
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

// Settings is content of the island, not a second app or window. Every control
// writes a real Config key; changes are live, so there is no Save. The card
// height follows the active page, which is what makes the notch feel fluid.
Item {
    id: root

    property string screenName: ""
    property DevicePageCache deviceCache: localDeviceCache
    readonly property Item devicePageHost: shownTab === "device" ? pageLoader : null
    readonly property Item currentPage: devicePageHost ? deviceCache.item : pageLoader.item
    onCurrentPageChanged: syncPageSize()

    DevicePageCache {
        id: localDeviceCache
        parking: root
        host: root.deviceCache === localDeviceCache ? root.devicePageHost : null
    }

    readonly property bool widePage: shownTab === "device" || shownTab === "keybinds"
    readonly property real preferredWidth: 1104
    readonly property real chromeHeight: pageLoader.y + Theme.spaceLarge
    readonly property real preferredHeight: Math.max(shownTab === "device" ? 650 : shownTab === "keybinds" ? 740
        : ["notifications", "notifications/popups", "sound", "power", "location", "about"].includes(shownTab) ? 535 : 420,
        Math.min(widePage ? 880 : 700, root.chromeHeight + Math.max(300, root.pageContentHeight)))

    property real pageContentHeight: 0
    readonly property string shownTab: Ui.settingsTab
    readonly property real sidebarWidth: Math.min(208, Math.max(120, width * 0.29))

    Shortcut {
        sequence: "Ctrl+F"
        onActivated: settingsSearch.forceActiveFocus()
    }

    function syncPageSize() {
        const item = currentPage;
        if (!item)
            return;
        const h = item.contentHeight !== undefined ? item.contentHeight : item.implicitHeight;
        if (h > 0)
            root.pageContentHeight = h;
    }

    readonly property var pages: [
        { id: "appearance", label: "Appearance", glyph: "\uf1fc", group: "Personalization" },
        { id: "wallpaper", label: "Wallpaper", glyph: "\uf03e" },
        { id: "lock", label: "Lock Screen", glyph: "\uf023" },
        { id: "extras", label: "Extras", glyph: "\uf0d0" },
        { id: "bar", label: "Island", glyph: "\uf0c9", group: "Shell" },
        { id: "launcher", label: "Launcher", glyph: "\uf002" },
        { id: "keybinds", label: "Shortcuts", glyph: "\uf11c" },
        { id: "notifications", label: "Notifications", glyph: "\uf0f3" },
        { id: "sound", label: "Sound", glyph: "\uf028", group: "System" },
        { id: "power", label: "Power", glyph: "\uf011" },
        { id: "location", label: "Location & Units", glyph: "\uf041" },
        { id: "wifi", label: "Wi-Fi", glyph: Util.wifiGlyph },
        { id: "bluetooth", label: "Bluetooth", glyph: "\uf293" },
        { id: "integrations", label: "Integrations", glyph: "\uf0c1", group: "Advanced" },
        { id: "device", label: "Device", glyph: "\uf109" },
        { id: "about", label: "About", glyph: "\uf05a" }
    ]

    readonly property var searchTerms: ({
        appearance: "theme light dark matugen font colors smoked glass blur border shape radius corners",
        wallpaper: "background transition slideshow live video shuffle wallpaper library animation widgets",
        lock: "lockscreen password preview lock layout widgets",
        extras: "seasonal christmas holiday theme particle effects falling snow accumulation spawn rate flakes density",
        bar: "island notch dashboard layout widgets clock battery position monitor",
        launcher: "apps search grid list preview terminal",
        keybinds: "keyboard keybind binding shortcuts app command hotkey hyprland",
        notifications: "history dnd do not disturb",
        "notifications/popups": "media track song battery brightness workspace popup timeout sound",
        sound: "audio speaker microphone volume mixer sink output",
        power: "battery sleep suspend shutdown restart power profile",
        location: "weather temperature fahrenheit celsius units city",
        wifi: "wi fi wireless internet network ssid",
        bluetooth: "headphones earbuds devices pair",
        integrations: "applications app theming config",
        device: "computer specs hardware drives storage mount disk display gpu cpu kernel ram memory",
        about: "version credits license source github"
    })
    readonly property var searchRoutes: pages.concat([{ id: "notifications/popups", label: "Popups", glyph: "\uf0a2" }],
        Integrations.appList.map(app => ({ id: "integrations/" + app.id, label: app.label, glyph: "\uf0c1" })))
    readonly property var searchPages: {
        const words = settingsSearch.text.toLowerCase().trim().split(/\s+/).filter(Boolean);
        if (!words.length)
            return pages;
        return searchRoutes.filter(page => {
            const haystack = [page.label, page.id, searchTerms[page.id]].join(" ").toLowerCase();
            return words.every(word => haystack.includes(word));
        });
    }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink ? sink.audio : null
    readonly property var battery: UPower.displayDevice
    readonly property var bluetoothAdapter: Bluetooth.defaultAdapter
    readonly property var wifiDevice: findWifiDevice()
    property var selectedWifi: null
    property string wifiPassword: ""
    property bool wifiNeedsPassword: false
    property string wifiMessage: ""
    property var bluetoothRows: []
    property string bluetoothPairPrompt: ""
    property string bluetoothPairReply: ""

    function findWifiDevice() {
        const devices = Networking.devices.values || [];
        for (let i = 0; i < devices.length; i++) {
            if (devices[i].type === DeviceType.Wifi)
                return devices[i];
        }
        return null;
    }

    // Colour-role picker for the Yazi theme editor. Values are palette token
    // names so generated files keep following the live theme.
    function tokenSwatches(names) {
        const labels = {
            base: "Base", mantle: "Mantle", surface: "Surface",
            surface2: "Surface 2", line: "Line", text: "Text",
            muted: "Muted", faint: "Faint", accent: "Accent",
            red: "Red", green: "Green", yellow: "Yellow", blue: "Blue",
            teal: "Teal", mauve: "Mauve", peach: "Peach", pink: "Pink"
        };
        const colors = {
            base: Theme.base, mantle: Theme.mantle, surface: Theme.surface,
            surface2: Theme.surface2, line: Theme.line, text: Theme.text,
            muted: Theme.muted, faint: Theme.faint, accent: Theme.accent,
            red: Theme.red, green: Theme.green, yellow: Theme.yellow,
            blue: Theme.blue, teal: Theme.teal, mauve: Theme.mauve,
            peach: Theme.peach, pink: Theme.pink
        };
        return names.map(name => ({
            value: name,
            label: labels[name] || name,
            color: colors[name] || Theme.surface
        }));
    }

    function parentTab(tab) {
        return tab.split("/")[0];
    }

    function tabTitle(tab) {
        if (tab === "notifications/popups")
            return "Popups";
        const base = root.parentTab(tab);
        const page = root.pages.find(entry => entry.id === base);
        if (base === "integrations" && base !== tab) {
            const app = Integrations.appList.find(entry => entry.id === tab.split("/")[1]);
            return app ? app.label : "Integrations";
        }
        return page ? page.label : "Settings";
    }

    function connectWifi(network) {
        root.selectedWifi = network;
        root.wifiPassword = "";
        root.wifiNeedsPassword = false;
        root.wifiMessage = "Connecting…";
        network.connect();
    }

    function tryWifiPassword() {
        if (!root.selectedWifi || root.wifiPassword === "")
            return;
        root.selectedWifi.connectWithPsk(root.wifiPassword);
        root.wifiNeedsPassword = false;
        root.wifiMessage = "Connecting…";
    }

    function refreshBluetoothRows(output) {
        const rows = [];
        const sections = String(output || "").split("__PAIRED__");
        const paired = {};
        const pairedLines = (sections.length > 1 ? sections[1] : "").split("\n");
        for (let i = 0; i < pairedLines.length; i++) {
            const match = pairedLines[i].match(/^Device\s+([0-9A-Fa-f:]{17})\s+(.+)$/);
            if (match) paired[match[1]] = true;
        }
        const lines = sections[0].split("\n");
        for (let i = 0; i < lines.length; i++) {
            const match = lines[i].match(/^Device\s+([0-9A-Fa-f:]{17})\s+(.+)$/);
            if (match) rows.push({ address: match[1], name: match[2], paired: !!paired[match[1]] });
        }
        root.bluetoothRows = rows;
    }

    property string bluetoothStatus: ""
    property string forgetDevice: ""

    function bluetoothAction(action, address) {
        if (bluetoothOperation.running || bluetoothPairProcess.running)
            return;
        forgetDevice = "";
        bluetoothOperation.action = action;
        bluetoothOperation.address = address;
        bluetoothStatus = "Working…";
        bluetoothOperation.running = true;
    }

    Process {
        id: bluetoothOperation
        property string action: ""
        property string address: ""
        command: ["sh", "-c", "exec bluetoothctl --timeout 15 \"$1\" \"$2\" 2>&1", "_", action, address]
        stdout: StdioCollector { id: bluetoothOperationOutput }
        onExited: (code) => {
            const output = bluetoothOperationOutput.text.trim();
            const failed = code !== 0 || /failed|not available|not connected|not ready|not found/i.test(output);
            root.bluetoothStatus = failed ? output.split("\n").filter(Boolean).slice(-1)[0]
                || "Bluetooth action failed." : ({ connect: "Device connected", disconnect: "Device disconnected",
                    remove: "Device forgotten" })[action];
            if (!bluetoothListProcess.running)
                bluetoothListProcess.running = true;
        }
    }

    function beginBluetoothPair(address) {
        if (bluetoothOperation.running || bluetoothPairProcess.running)
            return;
        forgetDevice = "";
        bluetoothStatus = "";
        root.bluetoothPairPrompt = "Waiting for Bluetooth confirmation…";
        root.bluetoothPairReply = "";
        bluetoothPairProcess.exec(["bluetoothctl", "--agent", "KeyboardDisplay", "--timeout", "60", "pair", address]);
    }

    function readBluetoothPairOutput(value) {
        const line = String(value || "").trim();
        const lower = line.toLowerCase();
        if (lower.includes("enter pin") || lower.includes("confirm passkey") || lower.includes("authorize service") || lower.includes("yes/no"))
            root.bluetoothPairPrompt = line;
        else if (lower.includes("pairing successful"))
            root.bluetoothPairPrompt = "Paired successfully";
        else if (lower.includes("failed") || lower.includes("not available"))
            root.bluetoothPairPrompt = line;
        if (lower.startsWith("device ") || lower.includes("pairing successful"))
            bluetoothRefreshTimer.restart();
    }

    function sendBluetoothPairReply() {
        if (!bluetoothPairProcess.running || root.bluetoothPairReply === "")
            return;
        bluetoothPairProcess.write(root.bluetoothPairReply + "\n");
        root.bluetoothPairReply = "";
    }

    Binding {
        target: root.wifiDevice
        property: "scannerEnabled"
        value: Ui.settingsOpen && Ui.settingsTab === "wifi" && Networking.wifiEnabled
        when: root.wifiDevice !== null
    }

    Connections {
        target: Ui
        function onSettingsTabChanged() {
            if (Ui.settingsTab !== "bluetooth" && root.bluetoothAdapter)
                root.bluetoothAdapter.discovering = false;
        }
        function onSettingsOpenChanged() {
            if (!Ui.settingsOpen && root.bluetoothAdapter)
                root.bluetoothAdapter.discovering = false;
        }
    }

    Process {
        id: bluetoothListProcess
        command: ["sh", "-c", "bluetoothctl devices; printf '\\n__PAIRED__\\n'; bluetoothctl devices Paired"]
        stdout: StdioCollector {
            onStreamFinished: root.refreshBluetoothRows(this.text)
        }
    }

    Process {
        id: bluetoothPairProcess
        stdinEnabled: true
        command: []
        stdout: SplitParser {
            onRead: data => root.readBluetoothPairOutput(data)
        }
    }

    Timer { id: forgetTimer; interval: 4500; onTriggered: root.forgetDevice = "" }

    Timer {
        id: bluetoothRefreshTimer
        interval: 3000
        repeat: true
        running: Ui.settingsOpen && Ui.settingsTab === "bluetooth" &&
            !!root.bluetoothAdapter && root.bluetoothAdapter.enabled
        onTriggered: if (!bluetoothListProcess.running) bluetoothListProcess.running = true
        onRunningChanged: if (running && !bluetoothListProcess.running) bluetoothListProcess.running = true
    }

    Connections {
        target: pageLoader.item
        ignoreUnknownSignals: true

        function onContentHeightChanged() {
            root.syncPageSize();
        }

        function onImplicitHeightChanged() {
            root.syncPageSize();
        }
    }

    component SectionLabel: Text {
        property string label: ""
        color: Theme.m3OnSurfaceVariant
        font.family: Theme.font
        font.pixelSize: Theme.labelSize
        font.weight: Theme.weightSemibold
        text: label
        height: Theme.spaceLarge
    }

    component SettingInput: SurfaceInput {
        id: field

        property alias placeholder: field.placeholderText
        property bool secret: false
        signal committed(string value)

        echoMode: secret ? TextInput.Password : TextInput.Normal
        onEditingFinished: committed(text)
    }

    component SmallButton: CanvasButton {
        id: action

        property alias label: action.text

        leftPadding: Theme.spaceSmall
        font.pixelSize: Theme.labelSize
    }

    // A row of palette swatches. Used by the Yazi theme editor for each role.
    component TokenPicker: Row {
        id: picker
        property string value: ""
        property var tokens: []
        signal picked(string value)
        spacing: 6

        Repeater {
            model: picker.tokens

            delegate: Squircle {
                required property var modelData
                width: 18
                height: 18
                radius: 6
                color: modelData.color
                borderWidth: picker.value === modelData.value ? 2 : 1
                borderColor: picker.value === modelData.value ? Theme.m3OnSurface : Theme.glassBorder
                scale: swatchHover.containsMouse ? 1.15 : 1

                Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.easeOut } }

                Text {
                    anchors.centerIn: parent
                    visible: picker.value === modelData.value
                    text: "✓"
                    color: Theme.m3OnPrimary
                    font.family: Theme.font
                    font.pixelSize: Theme.captionSize
                    font.weight: Font.Bold
                }

                TouchArea {
                    id: swatchHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: picker.picked(modelData.value)
                }
            }
        }
    }

    // Compact per-app enable switch; the grid keeps every integration visible
    // without turning the page into a long list of rows.


    Row {
        anchors.fill: parent

        Item {
            width: root.sidebarWidth
            height: parent.height

            GlassCard {
                anchors.fill: parent
                anchors.margins: Theme.spaceSmall
                anchors.rightMargin: 0
            }

            Controls.TextField {
                id: settingsSearch
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: Theme.spaceMedium
                    topMargin: Theme.spaceLarge
                }
                height: Theme.controlHeight
                leftPadding: Theme.spaceXLarge
                rightPadding: clearSearch.visible ? Theme.controlHeight : Theme.spaceSmall
                placeholderText: root.sidebarWidth >= 165 ? "Search settings" : "Search"
                placeholderTextColor: Theme.m3OnSurfaceVariant
                color: Theme.m3OnSurface
                font.family: Theme.font
                font.pixelSize: Theme.labelSize
                Accessible.name: "Search settings"
                onAccepted: navReel.choose(navReel.focusedIndex)
                Keys.onDownPressed: navReel.moveBy(1)
                Keys.onUpPressed: navReel.moveBy(-1)
                Keys.onEscapePressed: event => {
                    if (settingsSearch.length) {
                        clear();
                        event.accepted = true;
                    }
                }
                background: Squircle {
                    radius: height / 2
                    color: Theme.m3SurfaceHigh
                    borderWidth: settingsSearch.activeFocus ? 1 : 0
                    borderColor: Theme.m3Primary
                }

                Text {
                    x: Theme.gap
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\uf002"
                    color: Theme.m3OnSurfaceVariant
                    font.family: Theme.iconFont
                    font.pixelSize: Theme.captionSize
                }

                CanvasButton {
                    id: clearSearch
                    visible: settingsSearch.length > 0
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.controlHeight
                    height: parent.height
                    glyph: "\uf00d"
                    quiet: true
                    Accessible.name: "Clear settings search"
                    onClicked: settingsSearch.clear()
                }
            }

            Item {
                id: navReel
                anchors {
                    top: settingsSearch.bottom
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                    margins: Theme.spaceMedium
                    topMargin: Theme.gap
                }
                clip: true

                readonly property var entries: root.searchPages
                readonly property var entryIndices: new Map(entries.map((page, index) => [page.id, index]))
                readonly property real headingHeight: Theme.spaceLarge
                readonly property real edgePadding: Theme.spaceXSmall
                readonly property real depthFalloff: 3.5
                readonly property real depthReduction: 0.2
                readonly property var headings: {
                    let height = 0;
                    return entries.map(page => {
                        if (page.group)
                            height += headingHeight;
                        return height;
                    });
                }
                readonly property int lastIndex: entries.length - 1
                readonly property real step: {
                    const minimum = Theme.controlHeight + Theme.spaceXSmall;
                    if (settingsSearch.length || lastIndex < 1)
                        return minimum;
                    return Math.max(minimum, (height - 2 * edgePadding - headings[lastIndex] - Theme.controlHeight)
                        / Motion.carouselDistance(lastIndex, depthFalloff, depthReduction));
                }
                readonly property real offset: {
                    if (lastIndex < 0)
                        return 0;
                    const firstTop = reelY(0) - headings[0];
                    const lastBottom = reelY(lastIndex) + Theme.controlHeight;
                    const topLimit = edgePadding - firstTop;
                    const bottomLimit = height - edgePadding - lastBottom;
                    if (bottomLimit > topLimit)
                        return topLimit;
                    const index = Util.clamp(center, 0, lastIndex);
                    const before = Math.floor(index);
                    const after = Math.min(lastIndex, before + 1);
                    const headingPosition = headings[before] + (headings[after] - headings[before]) * (index - before);
                    return Util.clamp((height - Theme.controlHeight) / 2 - headingPosition, bottomLimit, topLimit);
                }

                function reelY(index) {
                    return Motion.carouselDistance(index - center, depthFalloff, depthReduction) * step + headings[index];
                }
                readonly property int currentIndex: entries.findIndex(page => page.id === root.shownTab
                    || (settingsSearch.length === 0 && page.id === root.parentTab(root.shownTab)))
                property int focusedIndex: 0
                property real dragStart: 0
                property real dragPosition: 0
                property real wheelDelta: 0
                readonly property real center: reel.position.x
                readonly property int candidate: drag.active ? Math.round(dragPosition) : focusedIndex

                function resetPosition() {
                    focusedIndex = Math.max(0, currentIndex);
                }

                function choose(index) {
                    if (!entries[index])
                        return;
                    focusedIndex = index;
                    Ui.selectSettingsTab(entries[index].id);
                }

                function moveBy(step) {
                    const index = Util.clamp(focusedIndex + step, 0, Math.max(0, entries.length - 1));
                    if (settingsSearch.activeFocus && settingsSearch.length)
                        focusedIndex = index;
                    else
                        choose(index);
                }

                Component.onCompleted: resetPosition()
                onCurrentIndexChanged: resetPosition()
                onEntriesChanged: {
                    resetPosition();
                    Qt.callLater(() => reel.snap());
                }

                MotionSpring {
                    id: reel
                    target: Qt.vector4d(drag.active ? navReel.dragPosition : navReel.focusedIndex, 0, 0, 0)
                    tracking: drag.active
                    response: Motion.gestureResponse
                    tolerance: 0.008
                }

                DragHandler {
                    id: drag
                    target: null
                    xAxis.enabled: false
                    onActiveChanged: {
                        if (active) {
                            navReel.dragStart = navReel.center;
                            navReel.dragPosition = navReel.dragStart;
                        } else {
                            navReel.choose(Math.round(navReel.dragPosition));
                        }
                    }
                    onActiveTranslationChanged: {
                        if (active)
                            navReel.dragPosition = Util.clamp(navReel.dragStart - activeTranslation.y / navReel.step,
                                0, Math.max(0, navReel.entries.length - 1));
                    }
                }

                WheelHandler {
                    orientation: Qt.Vertical
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => {
                        navReel.wheelDelta -= event.angleDelta.y || 120 * event.pixelDelta.y / navReel.step;
                        const steps = Math.trunc(navReel.wheelDelta / 120);
                        if (steps) {
                            navReel.wheelDelta -= steps * 120;
                            navReel.moveBy(steps);
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    width: parent.width
                    visible: opacity > 0
                    opacity: navReel.entries.length === 0 ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Config.reduceMotion ? 0 : Motion.fast } }
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: "No settings found"
                    color: Theme.m3OnSurfaceVariant
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                }

                Repeater {
                    model: root.searchRoutes
                    delegate: Item {
                        id: slot

                        required property var modelData
                        readonly property int matchIndex: navReel.entryIndices.get(modelData.id) ?? -1
                        readonly property bool matched: matchIndex >= 0
                        readonly property real labelHeight: modelData.group ? navReel.headingHeight : 0
                        property real depth: 0

                        width: navReel.width
                        height: Theme.controlHeight + labelHeight
                        enabled: matched
                        visible: opacity > 0 && y + height > 0 && y < navReel.height
                        opacity: matched ? 1 : 0
                        x: matched ? 0 : -Theme.spaceMedium
                        z: navButton.checked ? 2 : matched ? 1 : 0
                        Behavior on x {
                            NumberAnimation { duration: Config.reduceMotion ? 0 : Motion.normal; easing.type: Motion.easeOut }
                        }
                        Behavior on opacity {
                            NumberAnimation { duration: Config.reduceMotion ? 0 : (slot.matched ? Motion.normal : Motion.fast) }
                        }
                        Binding on y {
                            when: slot.matched
                            value: slot.matched ? navReel.reelY(slot.matchIndex) + navReel.offset - slot.labelHeight : 0
                            restoreMode: Binding.RestoreNone
                        }
                        Binding on depth {
                            when: slot.matched
                            value: Motion.reveal(Math.abs(slot.matchIndex - navReel.center), 0, navReel.depthFalloff)
                            restoreMode: Binding.RestoreNone
                        }

                        Text {
                            x: Theme.spaceSmall
                            width: parent.width - 2 * x
                            height: slot.labelHeight
                            visible: height > 0
                            text: slot.modelData.group || ""
                            color: Theme.m3OnSurfaceVariant
                            font.family: Theme.font
                            font.pixelSize: Theme.captionSize
                            font.weight: Theme.weightSemibold
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }

                        CanvasButton {
                            id: navButton
                            width: parent.width
                            height: Theme.controlHeight
                            y: slot.labelHeight
                            scale: 1 - navReel.depthReduction * slot.depth
                            opacity: 1 - 0.35 * slot.depth
                            checked: slot.matchIndex === navReel.candidate
                            quiet: !checked
                            alignLeft: true
                            leftPadding: Theme.spaceSmall
                            rightPadding: Theme.spaceSmall
                            transform: MotionStretch {
                                origin: Qt.point(navButton.width / 2, navButton.height / 2)
                                velocity: Qt.point(0, 1)
                                along: Motion.stretchFactor(reel.velocity.x * navReel.step,
                                    Motion.controlStretchSpeed, Motion.controlStretch * 0.6)
                            }
                            glyph: slot.modelData.glyph
                            text: slot.modelData.label
                            onClicked: navReel.choose(slot.matchIndex)
                            Keys.onDownPressed: navReel.moveBy(1)
                            Keys.onUpPressed: navReel.moveBy(-1)
                        }
                    }
                }
            }

        }

        Item {
            width: Math.max(1, parent.width - root.sidebarWidth)
            height: parent.height

            Row {
                id: pageHeader
                anchors {
                    left: parent.left; right: parent.right; top: parent.top
                    leftMargin: Theme.spaceLarge; rightMargin: Theme.spaceLarge; topMargin: Theme.spaceMedium
                }
                height: Theme.controlHeight

                spacing: Theme.gap

                SmallButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.shownTab.includes("/")
                    label: "Back"
                    glyph: "\uf060"
                    onClicked: Ui.selectSettingsTab(root.parentTab(root.shownTab))
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.tabTitle(root.shownTab)
                    color: Theme.m3OnSurface
                    font.family: Theme.font
                    font.pixelSize: Theme.titleSize
                    font.weight: Theme.weightMedium
                }

            }

            CanvasButton {
                glyph: "\uf00d"
                quiet: true
                Accessible.name: "Close Settings"
                anchors {
                    right: parent.right
                    verticalCenter: pageHeader.verticalCenter
                    rightMargin: Theme.spaceLarge
                }
                onClicked: Ui.closeAll()
            }

            GlassCard {
                anchors {
                    left: parent.left
                    right: parent.right
                    top: pageHeader.bottom
                    bottom: parent.bottom
                    margins: Theme.spaceSmall
                }
            }

            Text {
                id: writeWarning
                anchors.top: pageHeader.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.spaceLarge
                height: Config.saveError ? implicitHeight : 0
                opacity: Config.saveError ? 1 : 0
                visible: opacity > 0
                Behavior on height { NumberAnimation { duration: Motion.contentIn } }
                Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                text: "Settings could not be saved. Check the configuration folder and try again."
                color: Theme.m3Error
                wrapMode: Text.Wrap
                font.family: Theme.font
                font.pixelSize: Theme.labelSize
            }

            Loader {
                id: pageLoader
                anchors {
                    left: parent.left; right: parent.right
                    top: pageHeader.bottom; bottom: parent.bottom
                    margins: Theme.spaceLarge
                    topMargin: Theme.spaceLarge + writeWarning.height + (writeWarning.height ? Theme.gap : 0)
                }
                opacity: 1
                sourceComponent: {
                    if (root.shownTab.startsWith("integrations/"))
                        return integrationDetailPage;
                    switch (root.shownTab) {
                    case "bar": return barPage;
                    case "launcher": return launcherPage;
                    case "wallpaper": return wallpaperPage;
                    case "lock": return lockPage;
                    case "extras": return extrasPage;
                    case "sound": return soundPage;
                    case "power": return powerPage;
                    case "location": return locationPage;
                    case "notifications": return notificationSettingsPage;
                    case "notifications/popups": return popupSettingsPage;
                    case "wifi": return wifiPage;
                    case "bluetooth": return bluetoothPage;
                    case "integrations": return integrationsPage;
                    case "keybinds": return keybindsPage;
                    case "about": return aboutPage;
                    case "device": return null;
                    default: return appearancePage;
                    }
                }

            }
        }
    }

    component ThemeGrid: Grid {
        required property var themes
        id: themeGrid
        width: parent.width
        columns: width >= 440 ? 3 : width >= 280 ? 2 : 1
        spacing: Theme.spaceXSmall
        property int hoveredIndex: -1

        Repeater {
            model: themeGrid.themes

            delegate: ThemeCard {
                required property var modelData
                required property int index
                width: (themeGrid.width - (themeGrid.columns - 1) * themeGrid.spacing) / themeGrid.columns
                themeData: modelData
                selected: Theme.activeId === modelData.id
                neighborDirection: themeGrid.hoveredIndex < 0 || themeGrid.hoveredIndex === index ? 0
                    : Math.sign(index % themeGrid.columns - themeGrid.hoveredIndex % themeGrid.columns)
                deEmphasized: themeGrid.hoveredIndex >= 0 && themeGrid.hoveredIndex !== index
                onHoveredChanged: {
                    if (hovered)
                        themeGrid.hoveredIndex = index;
                    else if (themeGrid.hoveredIndex === index)
                        themeGrid.hoveredIndex = -1;
                }
                onPicked: (id) => Config.setTheme(id)
            }
        }
    }

    Component {
        id: appearancePage

        Flickable {

            Controls.ScrollBar.vertical: EdgeScrollbar {}
            // Natural page width; the island card is sidebar + gutters + this.
            anchors.fill: parent
            contentWidth: Math.max(0, width - Theme.spaceSmall)
            contentHeight: appearanceColumn.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: appearanceColumn
                width: parent.width
                spacing: Theme.spaceMedium

                SectionLabel { label: "Wallpaper palette" }
                ThemeGrid { themes: Theme.dynamicThemes }

                Column {
                    width: parent.width
                    spacing: Theme.spaceMedium
                    visible: opacity > 0
                    enabled: Config.seasonalThemes
                    opacity: enabled ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation { duration: Motion.fast; easing.type: Motion.easeOut }
                    }

                    SectionLabel { label: "Seasonal" }
                    ThemeGrid { themes: Config.seasonalThemes || parent.visible ? Theme.seasonalThemes : [] }
                }

                SectionLabel { label: "Presets" }
                ThemeGrid { themes: Theme.presetThemes }

                SectionLabel { label: "Details"; topPadding: 4 }

                SettingRow {
                    width: parent.width
                    title: "Accent override"

                    SettingInput {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: Config.accentOverride
                        placeholder: "Theme accent"
                        onCommitted: (value) => Config.setAccentOverride(value.trim())
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Font family"

                    SettingInput {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: Config.fontFamily
                        placeholder: Theme.defaultFont
                        onCommitted: (value) => Config.setValue("fontFamily", value.trim())
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Bar radius"
                    description: "Base for the island bar and unpinned corners."

                    ValueSlider {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 190
                        from: 0
                        to: 64
                        step: 1
                        value: Config.radius
                        suffix: " px"
                        onMoved: (value) => Config.setValue("radius", Math.round(value))
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Reduce motion"
                    description: "Shorten transitions and turn off wobble, stretch and live wallpapers."
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.reduceMotion
                        onToggled: Config.toggleValue("reduceMotion")
                    }
                }

                SectionLabel { label: "Glass"; topPadding: 8 }

                SettingRow {
                    width: parent.width
                    title: "Compositor blur for surfaces"
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.blurSurfaces
                        onToggled: Config.toggleValue("blurSurfaces")
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Compositor blur behind desktop widgets"
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.blurDesktopWidgets
                        onToggled: Config.toggleValue("blurDesktopWidgets")
                    }
                }

                SectionLabel { label: "Rounding"; topPadding: 8 }

                SettingRow {
                    width: parent.width
                    title: "Screen corners"
                    description: "Round the four corners of each display."

                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.showScreenCorners
                        onToggled: Config.toggleValue("showScreenCorners")
                    }
                }

                SettingRow {
                    width: parent.width
                    visible: Config.showScreenCorners
                    title: "Screen corner radius"

                    ValueSlider {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 190
                        from: 6
                        to: 64
                        step: 1
                        value: Config.screenCornerRadius
                        suffix: " px"
                        onMoved: (value) => Config.setValue("screenCornerRadius", Math.round(value))
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Panels"
                    description: "Dashboard, settings, launcher and other surfaces."

                    ValueSlider {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 190
                        from: 6
                        to: 48
                        step: 1
                        value: Theme.radiusPanel
                        suffix: " px"
                        onMoved: (value) => Config.setValue("radiusPanel", Math.round(value))
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Cards"
                    description: "Inner cards, tiles and previews."

                    ValueSlider {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 190
                        from: 4
                        to: 32
                        step: 1
                        value: Theme.radiusCard
                        suffix: " px"
                        onMoved: (value) => Config.setValue("radiusCard", Math.round(value))
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Menus"
                    description: "Desktop context menu and media popover."

                    ValueSlider {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 190
                        from: 4
                        to: 32
                        step: 1
                        value: Theme.radiusMenu
                        suffix: " px"
                        onMoved: (value) => Config.setValue("radiusMenu", Math.round(value))
                    }
                }
                SectionLabel { label: "Wallpaper colours"; topPadding: 4 }

                SettingRow {
                    width: parent.width
                    title: "Live widget palette"
                    description: "Keep clocks and meters running through the directional color transition."
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.liveWidgetPalette
                        onToggled: Config.setValue("liveWidgetPalette", !Config.liveWidgetPalette)
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Palette mode"

                    Segmented {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 160
                        options: [{ value: "dark", label: "Dark" }, { value: "light", label: "Light" }]
                        current: Config.matugenMode
                        onSelected: (value) => Config.setValue("matugenMode", value)
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Regenerate palette"
                    description: Theme.matugenStatus || "Build a theme from the current wallpaper. Requires matugen."

                    SmallButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        label: "Generate"
                        glyph: "\uf0d0"
                        primary: Theme.isMatugen
                        onClicked: {
                            Theme.regenerate();
                            Ui.showToast("Matugen · generating");
                        }
                    }
                }
            }
        }
    }

    Component {
        id: extrasPage

        Flickable {
            anchors.fill: parent
            contentWidth: width
            contentHeight: extrasColumn.height
            interactive: !snowRange.dragging
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: EdgeScrollbar {}

            Column {
                id: extrasColumn
                width: parent.width
                spacing: Theme.spaceMedium

                SectionLabel { label: "Themes" }

                SettingRow {
                    width: parent.width
                    title: "Seasonal themes"
                    description: "Show holiday and seasonal palettes in Appearance."
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.seasonalThemes
                        onToggled: Config.toggleValue("seasonalThemes")
                    }
                }

                Column {
                    width: parent.width
                    spacing: Theme.spaceXSmall

                    SectionLabel { label: "Particle effects" }

                    Rectangle {
                        width: parent.width
                        implicitHeight: warningRow.implicitHeight + 2 * Theme.spaceSmall
                        radius: Theme.radiusSm
                        color: Theme.m3ErrorContainer
                        border.color: Theme.m3Error

                        RowLayout {
                            id: warningRow
                            anchors.fill: parent
                            anchors.leftMargin: Theme.spaceMedium
                            anchors.rightMargin: Theme.spaceMedium
                            spacing: Theme.spaceSmall

                            Text {
                                text: "\uf071"
                                font.family: Theme.iconFont
                                font.pixelSize: Theme.bodySize
                                color: Theme.m3Error
                                Accessible.ignored: true
                            }
                            Text {
                                Layout.fillWidth: true
                                text: "High resource use. Enable particle effects only occasionally."
                                color: Theme.m3OnErrorContainer
                                font.family: Theme.font
                                font.pixelSize: Theme.bodySize
                                font.weight: Theme.weightSemibold
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Falling snow"
                    description: Config.reduceMotion ? "Paused while Reduce Motion is on." : "Snow drifts over the desktop behind windows."
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.snowParticles
                        onToggled: Config.toggleValue("snowParticles")
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Snow spawn rate"
                    description: "1.0× is 1,100 flakes per minute per display."
                    contentWidth: Math.min(252, Math.round(width * 0.45))

                    ValueSlider {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        enabled: Config.snowParticles && !Config.reduceMotion
                        from: Config.snowRateMin
                        to: Config.snowRateMax
                        step: Config.snowRateMin / 10
                        keyboardStep: Config.snowRateMin / 2
                        value: Config.snowSpawnRate
                        formatValue: amount => (amount / Config.snowRateMin).toFixed(1) + "×"
                        onMoved: (amount) => {
                            if (amount !== Config.snowSpawnRate)
                                Config.setValue("snowSpawnRate", amount);
                        }
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Snowflake size"
                    description: "Minimum and maximum flake diameter."
                    contentWidth: Math.min(252, Math.round(width * 0.45))
                    implicitHeight: Theme.controlHeight + Theme.spaceMedium

                    ValueRangeSlider {
                        id: snowRange

                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        enabled: Config.snowParticles && !Config.reduceMotion
                        from: Config.snowSizeMin
                        to: Config.snowSizeMax
                        stepSize: 0.1
                        selection: Config.snowSizeRange
                        accessibleLabel: qsTr("Snowflake size")
                        formatValue: amount => amount.toFixed(1) + " px"
                        onRangeMoved: (minimum, maximum) => {
                            const lower = Math.round(minimum * 10) / 10;
                            const upper = Math.round(maximum * 10) / 10;
                            if (lower !== selection.x || upper !== selection.y)
                                Config.setValue("snowSizeRange", [lower, upper]);
                        }
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Particle interactions"
                    description: "Let snow collect on windows and widgets."
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        enabled: Config.snowParticles && !Config.reduceMotion
                        checked: Config.snowInteractions
                        onToggled: Config.toggleValue("snowInteractions")
                    }
                }
            }
        }
    }

    Component {
        id: barPage

        Flickable {

            Controls.ScrollBar.vertical: EdgeScrollbar {}
            anchors.fill: parent
            contentWidth: Math.max(0, width - Theme.spaceSmall)
            contentHeight: barColumn.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: barColumn
                width: parent.width
                spacing: Theme.spaceSmall

                SectionLabel { label: "Geometry" }

                SettingRow {
                    width: parent.width
                    title: "Position"

                    Segmented {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 190
                        options: [{ value: "top", label: "Top" }, { value: "bottom", label: "Bottom" }]
                        current: Config.barPosition
                        onSelected: (value) => Config.setValue("barPosition", value)
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Notch"
                    description: "Attach flush to the selected edge, with inward corners facing the screen."

                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.barFloating
                        onToggled: Config.toggleValue("barFloating")
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Reserve desktop space"
                    description: "Keep a fixed gap at this edge so windows do not sit under the island."

                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.barReserve
                        onToggled: Config.toggleValue("barReserve")
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Height"

                    ValueSlider {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 190
                        from: 28
                        to: 56
                        step: 2
                        value: Config.barHeight
                        suffix: " px"
                        onMoved: (value) => Config.setValue("barHeight", Math.round(value))
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Margin"

                    ValueSlider {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 190
                        from: 0
                        to: 20
                        step: 1
                        value: Config.barMargin
                        suffix: " px"
                        enabled: !Config.barFloating
                        onMoved: (value) => Config.setValue("barMargin", Math.round(value))
                    }
                }

                SectionLabel { label: "Layouts"; topPadding: 4 }

                SettingRow {
                    width: parent.width
                    title: "Share layouts across monitors"
                    description: "Island, expanded island, and dashboard"

                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.shareSurfaceLayouts
                        onToggled: CanvasLayout.setSharedSurfaces(!checked, root.screenName)
                    }
                }

                Repeater {
                    model: ["island", "expanded", "dashboard"]
                    delegate: SettingRow {
                        id: layoutRow
                        required property string modelData
                        width: parent.width
                        title: SurfaceLayout.names[modelData]
                        SmallButton {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            label: "Edit layout"
                            onClicked: Ui.openEditor(layoutRow.modelData, root.screenName, "objects", "bar")
                        }
                    }
                }


            }
        }
    }

    Component {
        id: launcherPage

        Flickable {

            Controls.ScrollBar.vertical: EdgeScrollbar {}
            anchors.fill: parent
            contentWidth: Math.max(0, width - Theme.spaceSmall)
            contentHeight: launcherColumn.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: launcherColumn
                width: parent.width
                spacing: Theme.spaceSmall

                SectionLabel { label: "Window" }

                SettingRow {
                    width: parent.width
                    title: "Layout"

                    Segmented {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 190
                        options: [{ value: "list", label: "List" }, { value: "grid", label: "Grid" }]
                        current: Config.launcherStyle
                        onSelected: (value) => Config.setValue("launcherStyle", value)
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Width"

                    ValueSlider {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 190
                        from: 520
                        to: 1000
                        step: 20
                        value: Config.launcherWidth
                        suffix: " px"
                        onMoved: (value) => Config.setValue("launcherWidth", Math.round(value))
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Preview pane"

                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.launcherPreview
                        onToggled: Config.toggleValue("launcherPreview")
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Terminal"
                    description: "Used for apps flagged as terminal-only."

                    SettingInput {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: Config.launcherTerminal
                        placeholder: "kitty"
                        onCommitted: (value) => Config.setValue("launcherTerminal", value.trim() || "kitty")
                    }
                }

                SectionLabel { label: "Behaviour"; topPadding: 4 }

                SettingRow {
                    width: parent.width
                    title: "Clear history"

                    SmallButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        label: "Clear"
                        glyph: "\uf014"
                        onClicked: {
                            Config.setValue("launcherHistory", "{}");
                            Ui.showToast("Launcher history cleared");
                        }
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Reload shell"

                    SmallButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        label: "Reload"
                        glyph: "\uf021"
                        onClicked: if (!Lock.active) Quickshell.reload(false)
                    }
                }

                SectionLabel { label: "Prefixes"; topPadding: 4 }

                Text {
                    width: parent.width
                    text: ">  run a shell command\nt   switch theme\nw  set wallpaper\ns   jump to a settings page"
                    color: Theme.m3OnSurfaceVariant
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                    lineHeight: 1.5
                }
            }
        }
    }

    Component {
        id: wallpaperPage

        Flickable {

            Controls.ScrollBar.vertical: EdgeScrollbar {}
            anchors.fill: parent
            contentWidth: Math.max(0, width - Theme.spaceSmall)
            contentHeight: wallpaperColumn.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: wallpaperColumn
                width: parent.width
                spacing: Theme.spaceMedium

                SectionLabel { label: "Desktop composition" }

                SettingRow {
                    width: parent.width
                    title: "Wallpaper and widgets"

                    SmallButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        label: "Open wallpaper editor"
                        primary: true
                        onClicked: Ui.openWallpaper(root.screenName)
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Widgets across displays"
                    description: "Add a shared widget layer in the wallpaper editor."
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.desktopSpanWidgets
                        onToggled: Config.toggleValue("desktopSpanWidgets")
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Reduce wallpaper motion"
                    description: "Show a still frame for video wallpapers."
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.wallpaperReducedMotion
                        onToggled: Config.toggleValue("wallpaperReducedMotion")
                    }
                }

                SectionLabel { label: "Source" }

                SettingRow {
                    width: parent.width
                    title: "Wallpaper folder"

                    SettingInput {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: Config.wallpaperDir
                        placeholder: "~/Pictures/Wallpapers"
                        onCommitted: (value) => Config.setWallpaperDir(value)
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Slideshow"
                    id: slideshow
                    property var presets: [0, 5, 15, 30, 60]
                    property bool showCustom: !presets.includes(Config.slideshowMinutes)

                    Segmented {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 330
                        options: [
                            { value: 0, label: "Off" },
                            { value: 5, label: "5m" },
                            { value: 15, label: "15m" },
                            { value: 30, label: "30m" },
                            { value: 60, label: "1h" },
                            { value: -1, label: "Custom" }
                        ]
                        current: slideshow.showCustom ? -1 : Config.slideshowMinutes
                        onSelected: (value) => {
                            slideshow.showCustom = value === -1;
                            if (value >= 0)
                                Config.setSlideshow(value);
                        }
                    }
                }

                SettingRow {
                    width: parent.width
                    visible: slideshow.showCustom
                    title: "Interval in minutes"
                    SettingInput {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: String(Config.slideshowMinutes || 10)
                        onCommitted: (value) => {
                            const minutes = Number(value);
                            if (Number.isInteger(minutes) && minutes >= 1 && minutes <= 10080)
                                Config.setSlideshow(minutes);
                            else
                                Ui.showToast("Enter 1–10080 minutes");
                        }
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Rescan folder"

                    SmallButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        label: "Rescan"
                        glyph: "\uf021"
                        onClicked: Wallpaper.refresh()
                    }
                }


            }
        }
    }

    Component {
        id: wifiPage

        Flickable {

            Controls.ScrollBar.vertical: EdgeScrollbar {}
            anchors.fill: parent
            contentWidth: Math.max(0, width - Theme.spaceSmall)
            contentHeight: wifiColumn.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: wifiColumn
                width: parent.width
                spacing: Theme.spaceSmall

                SectionLabel { label: "Wi-Fi" }

                SettingRow {
                    width: parent.width
                    title: "Wi-Fi"
                    description: !Networking.wifiHardwareEnabled ? "Hardware unavailable" : Networking.wifiEnabled ? "Scanning for available networks" : "Turn on to scan and connect"
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Networking.wifiEnabled
                        enabled: Networking.wifiHardwareEnabled
                        onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
                    }
                }

                SectionLabel { label: "Available networks"; topPadding: 3 }

                Squircle {
                    width: parent.width
                    height: 310
                    radius: 10
                    color: Theme.glassInset
                    borderWidth: 1
                    borderColor: Theme.glassBorder

                    ListView {
                        id: wifiList

                        Controls.ScrollBar.vertical: EdgeScrollbar {}
                        anchors.fill: parent
                        anchors.margins: Theme.gap
                        clip: true
                        spacing: Theme.spaceXSmall
                        model: Networking.wifiEnabled && root.wifiDevice
                            ? root.wifiDevice.networks.values
                            : []

                        delegate: SettingRow {
                            id: wifiRow
                            required property var modelData
                            readonly property var network: modelData
                            width: wifiList.width
                            height: 50
                            contentWidth: 176
                            title: String(network.name || "Hidden network")
                            description: network.connected
                                ? "Connected"
                                : (network.known ? "Saved · " : "") + Math.round(network.signalStrength * 100) + "% signal"

                            Connections {
                                target: wifiRow.network
                                function onConnectionFailed(reason) {
                                    if (root.selectedWifi === wifiRow.network) {
                                        root.wifiNeedsPassword = true;
                                        root.wifiMessage = "Enter the network password";
                                    }
                                }
                            }

                            Row {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4
                                SmallButton {
                                    label: wifiRow.network.connected ? "Disconnect" : "Connect"
                                    enabled: !wifiRow.network.stateChanging
                                    onClicked: {
                                        if (wifiRow.network.connected)
                                            wifiRow.network.disconnect();
                                        else
                                            root.connectWifi(wifiRow.network);
                                    }
                                }
                                SmallButton {
                                    visible: wifiRow.network.known && !wifiRow.network.connected
                                    label: "Forget"
                                    onClicked: wifiRow.network.forget()
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            width: parent.width - 24
                            horizontalAlignment: Text.AlignHCenter
                            visible: wifiList.count === 0
                            text: !Networking.wifiHardwareEnabled
                                ? "No Wi-Fi adapter found"
                                : (!Networking.wifiEnabled ? "Turn Wi-Fi on to scan" : "No networks found")
                            color: Theme.m3OnSurfaceVariant
                            font.family: Theme.font
                            font.pixelSize: Theme.captionSize
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                SettingRow {
                    visible: root.wifiNeedsPassword
                    width: parent.width
                    stacked: true
                    title: "Password · " + (root.selectedWifi ? root.selectedWifi.name : "Wi-Fi")
                    description: root.wifiMessage
                    Row {
                        width: parent.width
                        spacing: 6
                        SettingInput {
                            id: wifiPasswordInput
                            width: parent.width - 94
                            placeholder: "Password"
                            secret: true
                            text: root.wifiPassword
                            onTextChanged: root.wifiPassword = text
                            onCommitted: root.tryWifiPassword()
                        }
                        SmallButton { label: "Connect"; onClicked: root.tryWifiPassword() }
                    }
                }

                Text {
                    visible: root.wifiMessage !== "" && !root.wifiNeedsPassword
                    text: root.wifiMessage
                    color: Theme.m3OnSurfaceVariant
                    font.family: Theme.font
                    font.pixelSize: Theme.captionSize
                }
            }
        }
    }

    Component {
        id: bluetoothPage

        Flickable {

            Controls.ScrollBar.vertical: EdgeScrollbar {}
            anchors.fill: parent
            contentWidth: Math.max(0, width - Theme.spaceSmall)
            contentHeight: bluetoothColumn.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: bluetoothColumn
                width: parent.width
                spacing: Theme.spaceSmall

                SectionLabel { label: "Bluetooth" }

                SettingRow {
                    width: parent.width
                    title: "Bluetooth"
                    description: !root.bluetoothAdapter ? "Adapter unavailable" : root.bluetoothAdapter.enabled ? "Nearby and paired devices" : "Turn on to manage devices"
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: !!root.bluetoothAdapter && root.bluetoothAdapter.enabled
                        enabled: !!root.bluetoothAdapter
                        onToggled: { if (root.bluetoothAdapter) root.bluetoothAdapter.enabled = !root.bluetoothAdapter.enabled; }
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Scan for devices"
                    description: root.bluetoothAdapter && root.bluetoothAdapter.discovering ? "Scanning nearby" : "Search for new Bluetooth devices"
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: !!root.bluetoothAdapter && root.bluetoothAdapter.discovering
                        enabled: !!root.bluetoothAdapter && root.bluetoothAdapter.enabled
                        onToggled: if (root.bluetoothAdapter) root.bluetoothAdapter.discovering = !root.bluetoothAdapter.discovering
                    }
                }

                SectionLabel { label: "Devices"; topPadding: 3 }

                Squircle {
                    width: parent.width
                    height: 310
                    radius: 10
                    color: Theme.glassInset
                    borderWidth: 1
                    borderColor: Theme.glassBorder

                    ListView {
                        id: bluetoothList

                        Controls.ScrollBar.vertical: EdgeScrollbar {}
                        anchors.fill: parent
                        anchors.margins: Theme.gap
                        clip: true
                        spacing: Theme.spaceXSmall
                        model: root.bluetoothAdapter && root.bluetoothAdapter.enabled ? root.bluetoothRows : []

                        delegate: SettingRow {
                            id: bluetoothRow
                            required property var modelData
                            readonly property string address: String(modelData.address || "")
                            readonly property bool connected: (Bluetooth.devices.values || []).some((device) => device.address === address && device.connected)
                            width: bluetoothList.width
                            height: 50
                            contentWidth: 188
                            title: String(modelData.name || address)
                            description: connected ? "Connected" : (modelData.paired ? "Paired" : address)

                            Row {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4
                                SmallButton {
                                    label: bluetoothRow.connected ? "Disconnect" : (bluetoothRow.modelData.paired ? "Connect" : "Pair")
                                    enabled: !bluetoothOperation.running && !bluetoothPairProcess.running
                                    onClicked: {
                                        if (bluetoothRow.connected)
                                            root.bluetoothAction("disconnect", bluetoothRow.address);
                                        else if (bluetoothRow.modelData.paired)
                                            root.bluetoothAction("connect", bluetoothRow.address);
                                        else
                                            root.beginBluetoothPair(bluetoothRow.address);
                                    }
                                }
                                SmallButton {
                                    visible: !!bluetoothRow.modelData.paired && !bluetoothRow.connected
                                    label: root.forgetDevice === bluetoothRow.address ? "Forget?" : "Forget"
                                    enabled: !bluetoothOperation.running && !bluetoothPairProcess.running
                                    onClicked: {
                                        if (root.forgetDevice === bluetoothRow.address) {
                                            forgetTimer.stop();
                                            root.bluetoothAction("remove", bluetoothRow.address);
                                        } else {
                                            root.forgetDevice = bluetoothRow.address;
                                            forgetTimer.restart();
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            width: parent.width - 24
                            horizontalAlignment: Text.AlignHCenter
                            visible: bluetoothList.count === 0
                            text: !root.bluetoothAdapter ? "No Bluetooth adapter found" : (!root.bluetoothAdapter.enabled ? "Turn Bluetooth on to see devices" : "No devices found. Start scanning to discover nearby devices.")
                            color: Theme.m3OnSurfaceVariant
                            font.family: Theme.font
                            font.pixelSize: Theme.captionSize
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                Text {
                    visible: root.bluetoothStatus !== ""
                    width: parent.width
                    text: root.bluetoothStatus
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: Theme.m3OnSurfaceVariant
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                }

                SettingRow {
                    visible: root.bluetoothPairPrompt !== ""
                    width: parent.width
                    stacked: true
                    title: "Pairing"
                    description: root.bluetoothPairPrompt
                    Row {
                        visible: bluetoothPairProcess.running && !root.bluetoothPairPrompt.startsWith("Paired successfully")
                        width: parent.width
                        spacing: 6
                        SettingInput {
                            width: parent.width - 86
                            placeholder: "PIN, passkey, yes or no"
                            text: root.bluetoothPairReply
                            onTextChanged: root.bluetoothPairReply = text
                            onCommitted: root.sendBluetoothPairReply()
                        }
                        SmallButton { label: "Send"; onClicked: root.sendBluetoothPairReply() }
                    }
                }
            }
        }
    }

    Component {
        id: lockPage

        Flickable {
            contentWidth: Math.max(0, width - Theme.spaceSmall)
            contentHeight: lockColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: EdgeScrollbar {}

            Column {
                id: lockColumn
                width: parent.width
                spacing: Theme.spaceMedium

                SectionLabel { label: "Lock screen preview" }

                Squircle {
                    id: lockPreview
                    width: parent.width
                    readonly property var output: Quickshell.screens.find(screen => screen.name === root.screenName)
                    readonly property real aspect: output && output.height > 0 ? output.width / output.height : 16 / 9
                    height: Math.min(width / aspect, 284)
                    radius: Theme.radiusCard
                    clipContent: true

                    LockView {
                        width: 1280
                        height: width / lockPreview.aspect
                        scale: Math.min(lockPreview.width / width, lockPreview.height / height)
                        x: (lockPreview.width - width * scale) / 2
                        y: (lockPreview.height - height * scale) / 2
                        transformOrigin: Item.TopLeft
                        interactive: false
                        screenName: root.screenName
                        widgetRenderScale: Math.max(0.01, scale)
                    }
                }

                Flow {
                    width: parent.width
                    spacing: Theme.gap

                    SmallButton {
                        label: "Edit layout"
                        primary: true
                        onClicked: Ui.openEditor("lock", root.screenName, "objects")
                    }
                    SmallButton {
                        label: "Edit background"
                        onClicked: Ui.openEditor("lock", root.screenName, "background")
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Minimal lock screen"
                    description: "Show the clock, date, and password island."
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.lockMinimal
                        onToggled: Config.toggleValue("lockMinimal")
                    }
                }

                SectionLabel { label: "Session" }

                SettingRow {
                    width: parent.width
                    title: "Lock now"
                    description: "Super + L also locks the session."

                    SmallButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        label: "Lock"
                        glyph: "\uf023"
                        onClicked: Lock.lock()
                    }
                }
            }
        }
    }

    Component {
        id: notificationSettingsPage

        Column {
            width: parent.width
            spacing: Theme.gap

            SettingRow {
                width: parent.width
                title: "Do Not Disturb"
                ToggleSwitch {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    checked: Config.dnd
                    onToggled: Notif.toggleDnd()
                }
            }

            SettingRow {
                width: parent.width
                title: "Popups"
                description: "Choose what appears over your desktop."
                SmallButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    label: "Open"
                    onClicked: Ui.selectSettingsTab("notifications/popups")
                }
            }

            SettingRow {
                width: parent.width
                title: "Notification history"
                SmallButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    label: "Open"
                    onClicked: Ui.openNotifications(root.screenName)
                }
            }
        }
    }

    Component {
        id: popupSettingsPage

        Flickable {
            clip: true
            contentWidth: Math.max(0, width - Theme.spaceSmall)
            contentHeight: popupOptions.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: EdgeScrollbar {}

            Column {
                id: popupOptions
            width: parent.width
                spacing: Theme.gap

                SectionLabel { label: "Notifications" }

                SettingRow {
                    width: parent.width
                    title: "App banners"
                    description: "Critical alerts always appear."
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.notificationBanners
                        onToggled: Config.toggleValue("notificationBanners")
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Low-priority banners"
                    enabled: Config.notificationBanners
                    opacity: enabled ? 1 : 0.55
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Config.lowPriorityBanners
                        onToggled: Config.toggleValue("lowPriorityBanners")
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Default duration"
                    description: "Used when the app supplies no duration."
                    enabled: Config.notificationBanners
                    opacity: enabled ? 1 : 0.55
                    ValueSlider {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 156
                        from: 3
                        to: 12
                        value: Config.notificationSeconds
                        suffix: " s"
                        onMoved: (value) => Config.setValue("notificationSeconds", value)
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Banner preview"
                    SmallButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        label: "Preview"
                        onClicked: {
                            Ui.closeSettings();
                            IslandState.sampleNotification();
                        }
                    }
                }

                SectionLabel { label: "Island feedback" }

                Repeater {
                    model: [
                        { title: "Track changes", detail: "Show the new track during Do Not Disturb, too.", key: "mediaBanners" },
                        { title: "Workspace changes", key: "showWorkspaces" },
                        { title: "System feedback", detail: "Volume, Do Not Disturb and shell status.", key: "systemPopups" }
                    ]
                    delegate: SettingRow {
                        required property var modelData
                        width: parent.width
                        title: modelData.title
                        description: modelData.detail || ""
                        ToggleSwitch {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            checked: Config[modelData.key]
                            onToggled: Config.toggleValue(modelData.key)
                        }
                    }
                }
            }
        }
    }

    Component {
        id: soundPage

        Flickable {

            Controls.ScrollBar.vertical: EdgeScrollbar {}
            anchors.fill: parent
            contentWidth: Math.max(0, width - Theme.spaceSmall)
            contentHeight: systemColumn.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: systemColumn
                width: parent.width
                spacing: Theme.spaceSmall

                SettingRow {
                    width: parent.width
                    title: "Audio output"
                    description: root.sink ? root.sink.description : "No sink"

                    ValueSlider {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 190
                        enabled: root.audio !== null
                        // PipeWire uses a linear multiplier (1.0 = 100%).
                        // ValueSlider displays percentages, so convert both ways.
                        value: root.audio ? Util.percent(root.audio.volume) : 0
                        suffix: "%"
                        onMoved: (value) => {
                            if (root.audio) {
                                root.audio.volume = value / 100;
                            }
                        }
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Mute output"

                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: root.audio ? root.audio.muted : false
                        enabled: root.audio !== null
                        onToggled: {
                            if (root.audio)
                                root.audio.muted = !root.audio.muted;
                        }
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Audio mixer"

                    SmallButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        label: "Open"
                        glyph: "\uf028"
                        onClicked: Quickshell.execDetached(["pavucontrol"])
                    }
                }
            }
        }
    }

    Component {
        id: powerPage

        Flickable {

            Controls.ScrollBar.vertical: EdgeScrollbar {}
            anchors.fill: parent
            contentWidth: Math.max(0, width - Theme.spaceSmall)
            contentHeight: systemColumn.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: systemColumn
                width: parent.width
                spacing: Theme.spaceSmall

                Row {
                    width: parent.width
                    spacing: 8

                    CanvasButton {
                        text: "Lock"
                        glyph: "\uf023"
                        holdDuration: 400
                        Accessible.description: "Hold to confirm"
                        onHeld: Lock.lock()
                    }
                    CanvasButton {
                        text: "Suspend"
                        glyph: "\uf186"
                        holdDuration: 550
                        Accessible.description: "Hold to confirm"
                        enabled: !Ui.sessionBusy
                        onHeld: Ui.runSessionAction("suspend", ["systemctl", "suspend"], false)
                    }
                    SmallButton {
                        label: "Power menu"
                        glyph: "\uf011"
                        onClicked: {
                            Ui.closeSettings();
                            Ui.openPower();
                        }
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Battery"
                    description: root.battery && root.battery.isPresent
                        ? Math.round(root.battery.percentage) + "% · "
                            + (root.battery.state === UPowerDeviceState.Charging ? "charging" : "discharging")
                        : "No battery detected"
                }
            }
        }
    }

    Component {
        id: locationPage

        Flickable {

            Controls.ScrollBar.vertical: EdgeScrollbar {}
            anchors.fill: parent
            contentWidth: Math.max(0, width - Theme.spaceSmall)
            contentHeight: systemColumn.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: systemColumn
                width: parent.width
                spacing: Theme.spaceSmall

                SettingRow {
                    width: parent.width
                    title: "Temperature"
                    description: "Weather and CPU widgets"
                    contentWidth: Math.min(208, width * 0.48)

                    Segmented {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.contentWidth
                        options: [
                            { value: "celsius", label: "Celsius" },
                            { value: "fahrenheit", label: "Fahrenheit" }
                        ]
                        current: Config.temperatureUnit
                        onSelected: unit => Config.setValue("temperatureUnit", unit)
                    }
                }

                SectionLabel { label: "Location"; topPadding: 4 }

                LocationSettings { width: parent.width }
            }
        }
    }

    Component { id: keybindsPage; KeybindEditor {} }

    Component {
        id: integrationsPage

        Flickable {
            contentWidth: Math.max(0, width - Theme.spaceSmall)
            contentHeight: integrationsColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: EdgeScrollbar {}

            Column {
                id: integrationsColumn
                width: parent.width
                spacing: Theme.spaceSmall

                SectionLabel { label: "Apps" }

                Repeater {
                    model: Integrations.appList
                    delegate: Controls.Button {
                        id: appRow
                        required property var modelData

                        width: integrationsColumn.width
                        height: Theme.controlHeight + Theme.gap
                        leftPadding: Theme.spaceMedium
                        rightPadding: Theme.spaceMedium
                        onClicked: Ui.selectSettingsTab("integrations/" + modelData.id)
                        Accessible.name: modelData.label + " integration"

                        background: Rectangle {
                            radius: Theme.radiusSm
                            color: appRow.hovered ? Theme.m3SurfaceHigh : Theme.m3Surface
                            border.width: appRow.visualFocus ? 2 : 0
                            border.color: Theme.m3Primary
                        }

                        contentItem: Item {
                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: appRow.modelData.label
                                color: Theme.m3OnSurface
                                font.family: Theme.font
                                font.pixelSize: Theme.bodySize
                                font.weight: Theme.weightMedium
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: Integrations.appEnabled(appRow.modelData.id) ? "Enabled  ›" : "Off  ›"
                                color: Theme.m3OnSurfaceVariant
                                font.family: Theme.font
                                font.pixelSize: Theme.labelSize
                            }
                        }
                    }
                }

                SectionLabel { label: "Export defaults"; topPadding: Theme.gap }
                SettingRow {
                    width: parent.width
                    title: "Generate app themes"
                    description: Integrations.option("enabled", true)
                        ? "Every enabled app follows the live Lunara palette. Hand-authored settings stay untouched."
                        : "Palette export is paused. Existing generated files stay as they are."

                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Integrations.option("enabled", true)
                        onToggled: Integrations.toggleOption("enabled")
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Terminal opacity"
                    description: "Applied to kitty, Ghostty, and terminal-style surfaces."

                    ValueSlider {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        value: Number(Integrations.option("opacity", 0.85))
                        from: 0.5
                        to: 1.0
                        step: 0.01
                        decimals: 2
                        onMoved: (value) => Integrations.setOption("opacity", value)
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "GUI opacity"
                    description: "Applied to Zed, GTK, Vesktop, and other app chrome."

                    ValueSlider {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        value: Number(Integrations.option("opacityGui", 0.88))
                        from: 0.5
                        to: 1.0
                        step: 0.01
                        decimals: 2
                        onMoved: (value) => Integrations.setOption("opacityGui", value)
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Reload open apps"
                    description: "Signal kitty and Neovim, and reload Hyprland after a palette change."

                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Integrations.option("reload", true)
                        onToggled: Integrations.toggleOption("reload")
                    }
                }

                SettingRow {
                    width: parent.width
                    title: "Create backups"
                    description: "Save the previous version of each generated file before overwriting it."

                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Integrations.option("backup", true)
                        onToggled: Integrations.toggleOption("backup")
                    }
                }

                Text {
                    width: parent.width
                    visible: Integrations.status !== ""
                    text: Integrations.status
                    textFormat: Text.PlainText
                    color: text.includes("failed") ? Theme.m3Error : Theme.m3OnSurfaceVariant
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                }
            }
        }
    }

    Component {
        id: integrationDetailPage

        Flickable {
            id: detail
            readonly property string appId: root.shownTab.slice("integrations/".length)

            contentWidth: Math.max(0, width - Theme.spaceSmall)
            contentHeight: detailColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: EdgeScrollbar {}

            Column {
                id: detailColumn
                width: parent.width
                spacing: Theme.spaceSmall

                SettingRow {
                    width: parent.width
                    title: "Generate Lunara theme"

                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Integrations.appEnabled(detail.appId)
                        onToggled: Integrations.toggleApp(detail.appId)
                    }
                }

                Loader {
                    width: parent.width
                    sourceComponent: {
                        switch (detail.appId) {
                        case "yazi": return yaziOptions;
                        case "nautilus": return nautilusOptions;
                        case "kitty": return kittyOptions;
                        case "zed": return zedOptions;
                        case "hyprland": return hyprlandOptions;
                        case "spicetify": return spicetifyOptions;
                        default: return null;
                        }
                    }
                }
            }
        }
    }

    Component {
        id: nautilusOptions
        Column {
            spacing: Theme.spaceSmall

            SettingRow {
                width: parent.width
                title: "Open Files"
                description: "Launch Nautilus in your home folder."

                SmallButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    label: "Open"
                    onClicked: Quickshell.execDetached(["nautilus", "--new-window", Config.home])
                }
            }
        }
    }

    Component {
        id: yaziOptions
        Column {
            spacing: Theme.spaceSmall
            SettingRow {
                width: parent.width
                title: "Background"
                contentWidth: Math.min(304, width / 2)
                description: "Terminal uses kitty’s background."

                Segmented {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    options: [
                        { value: "terminal", label: "Terminal" },
                        { value: "surface", label: "Surface" },
                        { value: "mantle", label: "Mantle" },
                        { value: "base", label: "Base" }
                    ]
                    current: Integrations.appValue("yazi", "background", "terminal")
                    onSelected: (value) => Integrations.setAppValue("yazi", "background", value)
                }
            }

            SettingRow {
                width: parent.width
                title: "Foreground"

                TokenPicker {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    value: Integrations.appValue("yazi", "foreground", "text")
                    tokens: root.tokenSwatches(["text", "muted", "faint"])
                    onPicked: (value) => Integrations.setAppValue("yazi", "foreground", value)
                }
            }

            SettingRow {
                width: parent.width
                title: "Accent"
                description: "Mode labels, titles, and the cwd highlight."

                TokenPicker {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    value: Integrations.appValue("yazi", "accent", "accent")
                    tokens: root.tokenSwatches(["accent", "blue", "teal", "green", "yellow", "pink", "mauve", "peach"])
                    onPicked: (value) => Integrations.setAppValue("yazi", "accent", value)
                }
            }

            SettingRow {
                width: parent.width
                title: "Selection"
                description: "Selected files, active tabs, and picked values."

                TokenPicker {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    value: Integrations.appValue("yazi", "selection", "accent")
                    tokens: root.tokenSwatches(["accent", "blue", "teal", "green", "yellow", "pink"])
                    onPicked: (value) => Integrations.setAppValue("yazi", "selection", value)
                }
            }

            SettingRow {
                width: parent.width
                title: "Borders"
                description: "Pane dividers, dialogs, and the which-key frame."

                TokenPicker {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    value: Integrations.appValue("yazi", "border", "line")
                    tokens: root.tokenSwatches(["line", "surface2", "faint", "muted", "accent"])
                    onPicked: (value) => Integrations.setAppValue("yazi", "border", value)
                }
            }

            SettingRow {
                width: parent.width
                title: "Border symbol"

                Segmented {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    options: [
                        { value: "│", label: "│" },
                        { value: "┃", label: "┃" },
                        { value: " ", label: "None" }
                    ]
                    current: Integrations.appValue("yazi", "borderSymbol", "│")
                    onSelected: (value) => Integrations.setAppValue("yazi", "borderSymbol", value)
                }
            }

            SettingRow {
                width: parent.width
                title: "Reset Yazi theme"

                SmallButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    label: "Reset"
                    onClicked: Integrations.resetYazi()
                }
            }
        }
    }

    Component {
        id: kittyOptions
        Column {
            spacing: Theme.spaceSmall
            SettingRow {
                width: parent.width
                title: "Window opacity"
                description: "Overrides the global terminal opacity for kitty only."

                ValueSlider {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    value: Number(Integrations.appValue("kitty", "opacity", 0.85))
                    from: 0.5
                    to: 1.0
                    step: 0.01
                    decimals: 2
                    onMoved: (value) => Integrations.setAppValue("kitty", "opacity", value)
                }
            }

            SettingRow {
                width: parent.width
                title: "Background blur"

                ToggleSwitch {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    checked: Integrations.appValue("kitty", "blur", true) !== false
                    onToggled: Integrations.setAppValue("kitty", "blur",
                        Integrations.appValue("kitty", "blur", true) === false)
                }
            }
        }
    }

    Component {
        id: zedOptions
        Column {
            spacing: Theme.spaceSmall
            SettingRow {
                width: parent.width
                title: "Surface opacity"

                ValueSlider {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    value: Number(Integrations.appValue("zed", "opacity", 0.88))
                    from: 0.5
                    to: 1.0
                    step: 0.01
                    decimals: 2
                    onMoved: (value) => Integrations.setAppValue("zed", "opacity", value)
                }
            }
        }
    }

    Component {
        id: hyprlandOptions
        Column {
            spacing: Theme.spaceSmall
            SettingRow {
                width: parent.width
                title: "Window border colors"
                description: Config.integrateHyprland
                    ? "Active uses Lunara accent; inactive uses Lunara surface. Hyprland reloads automatically."
                    : "Use Lunara colors for active and inactive window borders. Your Hyprland palette stays in control while off."

                ToggleSwitch {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    checked: Config.integrateHyprland
                    onToggled: {
                        Config.toggleValue("integrateHyprland");
                        Ui.showToast(Config.integrateHyprland
                            ? "Hyprland colors linked" : "Hyprland colors restored");
                    }
                }
            }
        }
    }

    Component {
        id: spicetifyOptions
        Column {
            spacing: Theme.spaceSmall
            SettingRow {
                width: parent.width
                title: "Apply Spicetify automatically"

                ToggleSwitch {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    checked: Integrations.option("applySpicetify", false)
                    onToggled: Integrations.toggleOption("applySpicetify")
                }
            }
        }
    }

    Component {
        id: aboutPage

        ColumnLayout {
            width: parent.width
            spacing: Theme.spaceMedium

            LunaraWordmark {
                id: wordmark

                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Math.min(implicitWidth, parent.width)
                Layout.topMargin: Theme.spaceMedium
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceXSmall

                LunaraCredit {
                    Layout.alignment: Qt.AlignHCenter
                    phase: wordmark.phase
                    moving: wordmark.moving
                }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: "A Material 3 desktop shell for Hyprland, built with Quickshell."
                    color: Theme.m3OnSurfaceVariant
                    font.family: Theme.font
                    font.pixelSize: Theme.bodySize
                }
            }

            Flow {
                Layout.fillWidth: true
                Layout.topMargin: Theme.spaceSmall
                spacing: Theme.gap

                CanvasButton {
                    text: "Source code"
                    glyph: "\uf09b"
                    onClicked: Qt.openUrlExternally("https://github.com/solynxdev/lunara")
                }
                CanvasButton {
                    text: "Report an issue"
                    glyph: "\uf188"
                    onClicked: Qt.openUrlExternally("https://github.com/solynxdev/lunara/issues")
                }
                CanvasButton {
                    text: "Credits"
                    glyph: "\uf05a"
                    onClicked: Qt.openUrlExternally("https://github.com/solynxdev/lunara/tree/main/vendor/serpantinum")
                }
            }
        }
    }
}
