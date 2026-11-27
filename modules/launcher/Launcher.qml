import Quickshell
import Quickshell.Io
import "../.."
import QtQuick
import QtQuick.Controls as Controls

// Launcher content lives inside the island surface so its expanded state keeps
// the same pill/notch silhouette, placement, and input boundary.
FocusScope {
    id: root
    focus: true
    property string launchError: ""

    Keys.priority: Keys.BeforeItem
    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Escape) {
            Ui.closeLauncher();
            event.accepted = true;
        } else if (!input.activeFocus) {
            // Keep keys inside the launcher surface if the search field lost
            // focus; restore it for subsequent typing instead of leaking keys.
            input.forceActiveFocus();
            event.accepted = true;
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: Ui.launcherOpen
        onActivated: Ui.closeLauncher()
    }

    readonly property bool grid: Config.launcherStyle === "grid"
    // The preview pane is part of both modes. The grid needs more room for its
    // columns, so it only appears once the launcher is wide enough to keep at
    // least three tiles beside it.
    readonly property bool gridPreview: grid && Config.launcherPreview && width >= 500
    readonly property bool showPreview: gridPreview
        || (!grid && Config.launcherPreview && width >= 660)
    readonly property var actions: [
        { kind: "action", id: "settings", name: "Settings", desc: "Appearance, island, launcher, wallpaper", glyph: "\uf013", tab: "appearance" },
        { kind: "action", id: "wallpapers", name: "Wallpapers", desc: "", glyph: "\uf03e" },
        { kind: "action", id: "control", name: "Control Center", desc: "Volume, media, network, calendar", glyph: "\uf1de" },
        { kind: "action", id: "clipboard", name: "Clipboard", desc: "Search cliphist history", glyph: "\uf0ea" },
        { kind: "action", id: "lock", name: "Lock Screen", desc: "", glyph: "\uf023" },
        { kind: "action", id: "power", name: "Power", desc: "Sleep, restart, shut down", glyph: "\uf011" },
        { kind: "action", id: "screenshot", name: "Screenshot region", desc: "Copy a selected area to the clipboard", glyph: "\uf030" },
        { kind: "action", id: "reload", name: "Reload shell", desc: "Reload Lunara after editing QML", glyph: "\uf021" }
    ]

    // Sorted once per DesktopEntries change, not per keystroke.
    readonly property var apps: {
        const source = DesktopEntries.applications.values || [];
        const entries = source.filter((entry) => !entry.noDisplay);
        entries.sort((a, b) => String(a.name || a.id || "").localeCompare(String(b.name || b.id || "")));
        return entries.map((entry) => ({
            kind: "app",
            id: entry.id || entry.name || "",
            name: entry.name || entry.id || "Application",
            desc: entry.genericName || entry.comment || "Application",
            glyph: "",
            searchName: String(entry.name || entry.id || "Application").toLowerCase(),
            searchDetails: [entry.genericName || entry.comment || "Application", entry.keywords, entry.execString].join(" ").toLowerCase(),
            entry: entry
        }));
    }

    readonly property var themeResults: {
        const query = modeQuery("t");
        return Theme.themes
            .filter((theme) => !query || (theme.name + " " + theme.id).toLowerCase().indexOf(query) >= 0)
            .map((theme) => ({
                kind: "theme",
                id: theme.id,
                name: theme.name,
                desc: theme.matugen ? "Generated from the current wallpaper" : (theme.dark === false ? "Light theme" : "Dark theme"),
                glyph: "\uf53f"
            }));
    }

    readonly property var wallpaperResults: {
        const query = modeQuery("w");
        return Wallpaper.files
            .filter((path) => !query || path.toLowerCase().indexOf(query) >= 0)
            .map((path) => ({
                kind: "wallpaper",
                id: path,
                path: path,
                name: path.split("/").pop(),
                desc: "Set wallpaper · matugen uses it for its palette",
                glyph: "\uf03e"
            }));
    }

    readonly property var settingsResults: {
        const query = modeQuery("s");
        const pages = [
            { tab: "appearance", name: "Appearance", desc: "Theme, accent, radius, font" },
            { tab: "bar", name: "Island", desc: "Position, notch and modules" },
            { tab: "lock", name: "Lock Screen", desc: "Lock layout and background" },
            { tab: "notifications", name: "Notifications", desc: "History and Do Not Disturb" },
            { tab: "notifications/popups", name: "Popups", desc: "App, track, workspace and system feedback" },
            { tab: "wifi", name: "Wi-Fi", desc: "Wireless networks" },
            { tab: "bluetooth", name: "Bluetooth", desc: "Nearby and paired devices" },
            { tab: "integrations", name: "Integrations", desc: "App appearance" },
            { tab: "launcher", name: "Launcher", desc: "Width, preview, terminal, history" },
            { tab: "wallpaper", name: "Wallpaper", desc: "Wallpaper editor, library and slideshow" },
            { tab: "sound", name: "Sound", desc: "Audio output, volume and mixer" },
            { tab: "power", name: "Power", desc: "Battery, lock and session actions" },
            { tab: "location", name: "Location & Units", desc: "Weather location, Celsius and Fahrenheit" },
            { tab: "keybinds", name: "Keybinds", desc: "Keyboard reference" },
            { tab: "about", name: "About", desc: "Version, source, and credits" }
        ];
        return pages.filter((page) => !query || (page.name + " " + page.desc).toLowerCase().indexOf(query) >= 0)
            .map((page) => ({
                kind: "settings",
                id: page.tab,
                tab: page.tab,
                name: page.name,
                desc: page.desc,
                glyph: "\uf085"
            }));
    }

    readonly property var results: {
        const raw = input.text;
        const command = raw.startsWith(">") ? raw.slice(1).trim() : "";
        if (raw.startsWith(">"))
            return command === "" ? [] : [{
                kind: "command", id: "command", name: command,
                desc: "Run in a shell", glyph: "\uf120", command: command
            }];

        const query = raw.trim().toLowerCase();
        if (raw.startsWith("t "))
            return themeResults;
        if (raw.startsWith("w "))
            return wallpaperResults;
        if (raw.startsWith("s "))
            return settingsResults;

        if (query === "")
            return actions.filter(action => action.id !== "reload").slice()
                .sort((a, b) => a.name.localeCompare(b.name)).concat(apps);

        const scored = [];
        for (let i = 0; i < actions.length; i++) {
            const action = actions[i];
            const score = matchScore(query, action.name.toLowerCase(), action.desc.toLowerCase());
            if (score > 0)
                scored.push(Object.assign({ score }, action));
        }
        for (let i = 0; i < apps.length; i++) {
            const app = apps[i];
            const score = matchScore(query, app.searchName, app.searchDetails);
            if (score > 0)
                scored.push(Object.assign({ score: score }, app));
        }
        scored.sort((a, b) => b.score - a.score || String(a.name).localeCompare(String(b.name)));
        return scored;
    }

    readonly property var visibleResults: results
    readonly property string filterKey: (grid ? "grid:" : "list:") + input.text
    readonly property var visibleKeys: new Set(visibleResults.map(entry => entry.kind + ":" + entry.id))
    // Columns are derived from the grid's own width so the preview pane takes
    // its space instead of squeezing tiles off the edge.
    readonly property int gridColumns: gridView.columns
    readonly property int gridCellHeight: 88

    readonly property var current: visibleResults.length > 0
        ? visibleResults[Util.clamp(Ui.launcherIndex, 0, visibleResults.length - 1)]
        : null

    ListModel {
        id: launchResults
        dynamicRoles: true
    }

    onVisibleResultsChanged: Qt.callLater(syncResults)

    function syncResults() {
        const desired = visibleResults;
        const keys = desired.map(entry => entry.kind + ":" + entry.id);
        const remaining = new Set(keys);
        for (let index = launchResults.count - 1; index >= 0; index--) {
            if (!remaining.has(launchResults.get(index).resultKey))
                launchResults.remove(index);
        }
        for (let index = 0; index < desired.length; index++) {
            const key = keys[index];
            let from = index;
            while (from < launchResults.count && launchResults.get(from).resultKey !== key)
                from++;
            if (from === launchResults.count) {
                launchResults.insert(index, { resultKey: key, result: desired[index], matchFilter: filterKey });
            } else {
                if (from !== index)
                    launchResults.move(from, index, 1);
                launchResults.setProperty(index, "result", desired[index]);
                launchResults.setProperty(index, "matchFilter", filterKey);
            }
        }
    }

    function modeQuery(prefix) {
        return input.text.slice(prefix.length + 1).trim().toLowerCase();
    }

    function matchScore(query, n, d) {
        if (n === query)
            return 100;
        if (n.startsWith(query))
            return 80;
        if (n.split(/[\s\-_.]+/).some((word) => word.startsWith(query)))
            return 60;
        if (n.indexOf(query) >= 0)
            return 45;
        if (d.indexOf(query) >= 0)
            return 25;
        return 0;
    }

    function spawn(command, workingDirectory) {
        launchError = "";
        launcherProcess.launchArgs = [workingDirectory || "", ...command];
        launcherProcess.running = true;
    }

    Process {
        id: launcherProcess
        property var launchArgs: []
        command: ["python3", Quickshell.shellPath("scripts/launch-app.py"), ...launchArgs]
        stderr: StdioCollector { id: launchOutput }
        onExited: (code) => {
            if (code === 0)
                Ui.closeLauncher();
            else
                root.launchError = launchOutput.text.trim() || "Could not start the application.";
        }
    }

    function activate(index) {
        if (launcherProcess.running || index < 0 || index >= visibleResults.length)
            return;
        const item = visibleResults[index];
        if (item.kind !== "app" && item.kind !== "command")
            Ui.closeLauncher();

        switch (item.kind) {
        case "command":
            spawn(["sh", "-c", item.command], "");
            break;
        case "app": {
            const entry = item.entry;
            if (!entry) {
                launchError = "This application is no longer available.";
                break;
            }

            const command = entry.command;

            if (!command || command.length === 0) {
                launchError = "No launch command for " + item.name;
                break;
            }

            // Convert the QML list into a regular JS array.
            const args = Array.from(command);

            // Respect applications that request a terminal.
            const launchCommand = entry.runInTerminal
                ? [Config.launcherTerminal, "--", ...args]
                : args;

            spawn(launchCommand, entry.workingDirectory);

            break;
        }
        case "theme":
            Config.setTheme(item.id);
            Theme.selectTheme(item.id);
            break;
        case "wallpaper":
            Wallpaper.setPath(item.path);
            break;
        case "settings":
            Ui.openSettings(item.tab);
            break;
        case "action":
            switch (item.id) {
            case "settings": Ui.openSettings(); break;
            case "wallpapers": Ui.openWallpaper(); break;
            case "control": Ui.openControl(); break;
            case "clipboard": Ui.openClipboard(); break;
            case "lock": Lock.lock(); break;
            case "power": Ui.openPower(); break;
            case "screenshot":
                Quickshell.execDetached(["sh", "-c", "grim -g \"$(slurp)\" - | wl-copy"]);
                break;
            case "reload": if (!Lock.active) Quickshell.reload(false); break;
            }
            break;
        }
    }

    Connections {
        target: Ui
        function onLauncherOpenChanged() {
            if (Ui.launcherOpen) {
                input.text = "";
                root.launchError = "";
                Ui.launcherIndex = 0;
                Ui.launcherQuery = "";
                Qt.callLater(() => input.forceActiveFocus());
                focusTimer.restart();
                focusRetry.restart();
            } else {
                focusTimer.stop();
                focusRetry.stop();
            }
        }
    }

    Component.onCompleted: {
        syncResults();
        if (Ui.launcherOpen) {
            Qt.callLater(() => input.forceActiveFocus());
            focusTimer.restart();
            focusRetry.restart();
        }
    }

    Timer { id: focusTimer; interval: 50; onTriggered: input.forceActiveFocus() }
    Timer { id: focusRetry; interval: 150; onTriggered: input.forceActiveFocus() }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
    }

    Column {
        anchors.fill: parent

        Item {
            id: inputRow
            width: parent.width
            height: Theme.controlHeight + 2 * Theme.spaceSmall + errorSpace
            property real errorSpace: root.launchError ? launchMessage.implicitHeight + Theme.gap : 0
            Behavior on errorSpace { NumberAnimation { duration: Motion.contentIn; easing.type: Motion.easeOut } }

            Text {
                id: launchMessage
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: Theme.spaceMedium
                anchors.rightMargin: Theme.spaceMedium
                text: root.launchError
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.m3Error
                font.family: Theme.font
                font.pixelSize: Theme.labelSize
                opacity: Motion.reveal(inputRow.errorSpace, 0, implicitHeight)
                visible: opacity > 0
                HoverHandler { id: launchMessageHover }
                Controls.ToolTip.visible: launchMessageHover.hovered && launchMessage.truncated
                Controls.ToolTip.text: root.launchError
            }

            SurfaceInput {
                id: input
                anchors {
                    left: parent.left
                    leftMargin: Theme.spaceMedium
                    right: modeChip.visible ? modeChip.left : parent.right
                    rightMargin: modeChip.visible ? Theme.gap : Theme.spaceMedium
                    top: parent.top
                    topMargin: Theme.spaceSmall
                }
                glyph: "\uf002"
                placeholderText: "Search apps"
                focus: true

                onTextChanged: {
                    Ui.launcherQuery = text;
                    root.launchError = "";
                    Ui.launcherIndex = 0;
                }

                Keys.onPressed: (event) => {
                    const count = root.visibleResults.length;
                    const step = root.grid ? root.gridColumns : 1;
                    if (event.key === Qt.Key_Down) {
                        if (count > 0)
                            Ui.launcherIndex = (Ui.launcherIndex + step) % count;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Up) {
                        if (count > 0)
                            Ui.launcherIndex = (Ui.launcherIndex - step + count * 2) % count;
                        event.accepted = true;
                    } else if (root.grid && input.text === "" && event.key === Qt.Key_Left) {
                        if (count > 0)
                            Ui.launcherIndex = (Ui.launcherIndex - 1 + count) % count;
                        event.accepted = true;
                    } else if (root.grid && input.text === "" && event.key === Qt.Key_Right) {
                        if (count > 0)
                            Ui.launcherIndex = (Ui.launcherIndex + 1) % count;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Tab) {
                        if (count > 0)
                            Ui.launcherIndex = (Ui.launcherIndex + 1) % count;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        root.activate(Ui.launcherIndex);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Escape) {
                        Ui.closeLauncher();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_PageDown) {
                        Ui.launcherIndex = Math.min(count - 1, Ui.launcherIndex + step * 3);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_PageUp) {
                        Ui.launcherIndex = Math.max(0, Ui.launcherIndex - step * 3);
                        event.accepted = true;
                    }
                }
            }

            Squircle {
                id: modeChip
                anchors { right: parent.right; rightMargin: Theme.spaceMedium; verticalCenter: parent.verticalCenter }
                visible: input.text.startsWith(">") || input.text.startsWith("t ")
                    || input.text.startsWith("w ") || input.text.startsWith("s ")
                width: chipText.implicitWidth + 2 * Theme.gap
                height: Theme.spaceXLarge
                radius: height / 2
                color: Theme.m3SecondaryContainer

                Text {
                    id: chipText
                    anchors.centerIn: parent
                    text: input.text.startsWith(">") ? "Command"
                        : input.text.startsWith("t ") ? "Theme"
                        : input.text.startsWith("w ") ? "Wallpaper"
                        : "Settings"
                    color: Theme.m3OnSecondaryContainer
                    font.family: Theme.font
                    font.pixelSize: Theme.captionSize
                    font.weight: Font.Medium
                }
            }
        }

        Item {
            id: resultsArea
            width: parent.width
            height: parent.height - inputRow.height - footer.height

            GlassCard {
                anchors.fill: list
                visible: list.visible
            }

            ListView {
                id: list
                Controls.ScrollBar.vertical: EdgeScrollbar {}
                visible: !root.grid
                anchors {
                    left: parent.left; leftMargin: Theme.spaceSmall
                    top: parent.top; topMargin: Theme.gap
                    bottom: parent.bottom; bottomMargin: Theme.gap
                    right: root.showPreview ? preview.left : parent.right
                    rightMargin: root.showPreview ? Theme.gap : Theme.spaceSmall
                }
                model: launchResults
                reuseItems: true
                currentIndex: Ui.launcherIndex
                clip: true
                spacing: Theme.spaceXSmall
                boundsBehavior: Flickable.StopAtBounds
                highlightRangeMode: ListView.ApplyRange
                preferredHighlightBegin: 8
                preferredHighlightEnd: Math.max(8, height - 8)
                highlightMoveDuration: Motion.normal
                highlightResizeDuration: Motion.normal

                add: Transition {
                    ParallelAnimation {
                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.contentIn; easing.type: Motion.easeOut }
                        NumberAnimation { property: "scale"; from: 0.94; to: 1; duration: Motion.normal; easing.type: Easing.OutCubic }
                        NumberAnimation { property: "motionOffset"; from: 8; to: 0; duration: Motion.normal; easing.type: Easing.OutCubic }
                    }
                }
                remove: Transition {
                    SequentialAnimation {
                        ParallelAnimation {
                            NumberAnimation { property: "opacity"; to: 0; duration: Motion.fast; easing.type: Easing.OutCubic }
                            NumberAnimation { property: "scale"; to: 0.96; duration: Motion.contentOut; easing.type: Motion.easeOut }
                            NumberAnimation { property: "motionOffset"; to: -6; duration: Motion.contentOut; easing.type: Motion.easeOut }
                        }
                        PropertyAction { property: "leaving"; value: false }
                    }
                }
                displaced: Transition {
                    NumberAnimation { properties: "y"; duration: Motion.normal; easing.type: Easing.OutCubic }
                }
                move: Transition {
                    NumberAnimation { properties: "y"; duration: Motion.normal; easing.type: Easing.OutCubic }
                }

                highlight: Squircle {
                    id: selectedRow
                    visible: list.count > 0 && list.currentIndex >= 0
                    width: list.width
                    height: 48
                    radius: Theme.radiusCard
                    color: Theme.m3SecondaryContainer
                    opacity: 0.85
                    transform: TrackedStretch {
                        subject: selectedRow
                        amount: Motion.cardStretch
                    }
                }

                delegate: Item {
                    id: row
                    required property var result
                    required property string resultKey
                    required property string matchFilter
                    required property int index
                    readonly property var modelData: result
                    property real motionOffset: 0
                    property bool leaving: false
                    readonly property bool stillMatches: root.visibleKeys.has(resultKey)
                    enabled: !leaving && stillMatches && index >= 0
                    visible: (index >= 0 && stillMatches) || (leaving && matchFilter === root.filterKey)
                    transform: Translate { y: row.motionOffset }
                    ListView.onRemove: {
                        const point = row.mapToItem(list, 0, 0);
                        leaving = point.y < list.height && point.y + height > 0;
                    }
                    ListView.onReused: {
                        leaving = false;
                        opacity = 1;
                        scale = 1;
                        motionOffset = 0;
                    }

                    width: ListView.view.width
                    height: 48

                    Item {
                        anchors.fill: parent

                        Squircle {
                            anchors.fill: parent
                            radius: Theme.radiusCard
                            color: hover.containsMouse && index !== Ui.launcherIndex ? Theme.glassPanelHover : "transparent"
                            Behavior on color { ColorAnimation { duration: Motion.fast } }
                        }

                        Item {
                            id: iconBox
                            width: 28
                            height: 28
                            anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                            scale: hover.pressed ? Motion.pressedScale : hover.containsMouse ? 1.035 : 1
                            Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.easeOut } }

                            Text {
                                anchors.centerIn: parent
                                visible: modelData.glyph !== ""
                                text: modelData.glyph
                                color: index === Ui.launcherIndex ? Theme.m3OnSecondaryContainer : Theme.m3OnSurfaceVariant
                                font.family: Theme.iconFont
                                font.pixelSize: 16
                            }

                            Image {
                                id: appIcon
                                anchors.fill: parent
                                visible: modelData.kind === "app"
                                source: modelData.kind === "app" && modelData.entry
                                    ? Quickshell.iconPath(modelData.entry.icon, true) : ""
                                sourceSize.width: 28
                                sourceSize.height: 28
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                asynchronous: true
                            }
                        }

                        Column {
                            anchors {
                                left: iconBox.right; leftMargin: Theme.spaceSmall
                                right: parent.right; rightMargin: Theme.spaceSmall
                                verticalCenter: parent.verticalCenter
                            }
                            spacing: 1

                            Text {
                                width: parent.width
                                text: modelData.name
                                color: index === Ui.launcherIndex ? Theme.m3OnSecondaryContainer : Theme.m3OnSurface
                                font.family: Theme.font
                                font.pixelSize: Theme.bodySize
                                font.weight: index === Ui.launcherIndex ? Font.Medium : Font.Normal
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            Text {
                                width: parent.width
                                visible: text !== ""
                                text: modelData.desc
                                color: Theme.m3OnSurfaceVariant
                                font.family: Theme.font
                                font.pixelSize: Theme.captionSize
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                        }

                        TouchArea {
                            id: hover
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: Ui.launcherIndex = index
                            onClicked: root.activate(index)
                        }
                    }
                }
            }

            // macOS Launchpad-style grid: squircle tiles with the app name
            // beneath, apps only while the field is empty, all results once a
            // query is typed.
            GridView {
                id: gridView
                Controls.ScrollBar.vertical: EdgeScrollbar {}
                visible: root.grid
                anchors {
                    left: parent.left; leftMargin: Theme.spaceSmall
                    right: root.showPreview ? preview.left : parent.right
                    rightMargin: root.showPreview ? Theme.gap : Theme.spaceSmall
                    top: parent.top; topMargin: Theme.gap
                    bottom: parent.bottom; bottomMargin: Theme.gap
                }
                readonly property int columns: Math.max(2, Math.floor((width - 6) / 96))
                model: launchResults
                reuseItems: true
                cellWidth: width / columns
                cellHeight: root.gridCellHeight
                currentIndex: Ui.launcherIndex
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                highlightRangeMode: GridView.ApplyRange
                preferredHighlightBegin: 0
                preferredHighlightEnd: height
                highlightMoveDuration: Motion.normal
                highlightFollowsCurrentItem: false
                // Keyboard navigation must keep the selected tile on screen;
                // the highlight itself is an empty placeholder in grid mode.
                onCurrentIndexChanged: if (currentIndex >= 0)
                    positionViewAtIndex(currentIndex, GridView.Contain)
                onCountChanged: if (currentIndex >= 0)
                    positionViewAtIndex(currentIndex, GridView.Contain)

                add: Transition {
                    ParallelAnimation {
                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.contentIn; easing.type: Motion.easeOut }
                        NumberAnimation { property: "scale"; from: 0.94; to: 1; duration: Motion.normal; easing.type: Easing.OutCubic }
                        NumberAnimation { property: "motionOffset"; from: 8; to: 0; duration: Motion.normal; easing.type: Easing.OutCubic }
                    }
                }
                remove: Transition {
                    SequentialAnimation {
                        ParallelAnimation {
                            NumberAnimation { property: "opacity"; to: 0; duration: Motion.fast; easing.type: Easing.OutCubic }
                            NumberAnimation { property: "scale"; to: 0.96; duration: Motion.contentOut; easing.type: Motion.easeOut }
                            NumberAnimation { property: "motionOffset"; to: -6; duration: Motion.contentOut; easing.type: Motion.easeOut }
                        }
                        PropertyAction { property: "leaving"; value: false }
                    }
                }
                displaced: Transition {
                    NumberAnimation { properties: "x,y"; duration: Motion.normal; easing.type: Easing.OutCubic }
                }
                move: Transition {
                    NumberAnimation { properties: "x,y"; duration: Motion.normal; easing.type: Easing.OutCubic }
                }

                highlight: Item {}

                delegate: Item {
                    id: tile
                    required property var result
                    required property string resultKey
                    required property string matchFilter
                    required property int index
                    readonly property var modelData: result
                    property real motionOffset: 0
                    property bool leaving: false
                    readonly property bool stillMatches: root.visibleKeys.has(resultKey)
                    enabled: !leaving && stillMatches && index >= 0
                    visible: (index >= 0 && stillMatches) || (leaving && matchFilter === root.filterKey)
                    transform: Translate { y: tile.motionOffset }
                    GridView.onRemove: {
                        const point = tile.mapToItem(gridView, 0, 0);
                        leaving = point.y < gridView.height && point.y + height > 0;
                    }
                    GridView.onReused: {
                        leaving = false;
                        opacity = 1;
                        scale = 1;
                        motionOffset = 0;
                    }

                    width: GridView.view.cellWidth
                    height: GridView.view.cellHeight

                    Item {
                        anchors.fill: parent

                        Squircle {
                            id: plate
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 5
                            width: 54
                            height: 54
                            radius: Theme.radiusCard
                            color: index === Ui.launcherIndex ? Theme.m3SecondaryContainer
                                : tileHover.containsMouse ? Theme.glassPanelHover : Theme.glassPanel
                            scale: tileHover.pressed ? Motion.pressedScale : tileHover.containsMouse ? 1.035 : 1
                            transform: TrackedStretch {
                                subject: plate
                                samplePosition: Qt.point(tile.x, tile.y)
                            }
                            Behavior on color { ColorAnimation { duration: Motion.fast } }
                            Behavior on scale {
                                NumberAnimation {
                                    duration: tileHover.pressed ? Motion.press : Motion.release
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Motion.quickOut
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: tile.modelData.glyph !== ""
                                text: tile.modelData.glyph
                                color: tile.index === Ui.launcherIndex ? Theme.m3OnSecondaryContainer : Theme.m3OnSurfaceVariant
                                font.family: Theme.iconFont
                                font.pixelSize: 22
                            }

                            Image {
                                anchors.centerIn: parent
                                width: 38
                                height: 38
                                visible: tile.modelData.kind === "app"
                                source: tile.modelData.kind === "app" && tile.modelData.entry
                                    ? Quickshell.iconPath(tile.modelData.entry.icon, true) : ""
                                sourceSize.width: 38
                                sourceSize.height: 38
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                asynchronous: true
                            }
                        }

                        Text {
                            anchors {
                                top: plate.bottom; topMargin: 5
                                left: parent.left; right: parent.right
                                leftMargin: 2; rightMargin: 2
                            }
                            text: tile.modelData.name
                            color: tile.index === Ui.launcherIndex ? Theme.m3OnSurface : Theme.m3OnSurfaceVariant
                            font.family: Theme.font
                            font.pixelSize: Theme.labelSize
                            font.weight: tile.index === Ui.launcherIndex ? Font.Medium : Font.Normal
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }

                        TouchArea {
                            id: tileHover
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: Ui.launcherIndex = tile.index
                            onClicked: root.activate(tile.index)
                        }
                    }
                }
            }

            GlassCard {
                id: preview
                visible: root.showPreview
                anchors {
                    right: parent.right; rightMargin: Theme.spaceSmall
                    top: parent.top; topMargin: Theme.gap
                    bottom: parent.bottom; bottomMargin: Theme.gap
                }
                width: Math.max(196, Math.min(260, parent.width * 0.34))

                Item {
                    id: previewBody
                    anchors.fill: parent
                    anchors.margins: Theme.spaceMedium

                    Column {
                        anchors.centerIn: parent
                        width: parent.width
                        spacing: Theme.spaceSmall
                        visible: !!root.current

                        Item {
                            width: 56
                            height: 56
                            anchors.horizontalCenter: parent.horizontalCenter

                            Text {
                                anchors.centerIn: parent
                                visible: !!root.current?.glyph
                                text: root.current ? root.current.glyph : ""
                                color: Theme.m3Primary
                                font.family: Theme.iconFont
                                font.pixelSize: 32
                            }

                            Image {
                                anchors.fill: parent
                                visible: root.current?.kind === "app" && !!root.current.entry
                                source: root.current && root.current.kind === "app" && root.current.entry
                                    ? Quickshell.iconPath(root.current.entry.icon, true) : ""
                                sourceSize.width: 56
                                sourceSize.height: 56
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                asynchronous: true
                            }
                        }

                        Text {
                            width: parent.width
                            text: root.current ? root.current.name : ""
                            color: Theme.m3OnSurface
                            font.family: Theme.font
                            font.pixelSize: 14
                            font.weight: Font.Medium
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: root.current ? root.current.desc : ""
                            color: Theme.m3OnSurfaceVariant
                            font.family: Theme.font
                            font.pixelSize: Theme.labelSize
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                        }

                        Text {
                            width: parent.width
                            text: {
                                if (!root.current)
                                    return "";
                                if (root.current.kind === "command")
                                    return "sh -c " + root.current.command;
                                if (root.current.kind === "app" && root.current.entry)
                                    return String(root.current.entry.execString || "");
                                if (root.current.kind === "wallpaper")
                                    return root.current.path;
                                if (root.current.kind === "theme")
                                    return root.current.id;
                                return "";
                            }
                            visible: text !== ""
                            color: Theme.m3OnSurfaceVariant
                            font.family: Theme.monoFont
                            font.pixelSize: Theme.captionSize
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideMiddle
                            maximumLineCount: 2
                        }
                    }
                }
            }

            // The placeholder already says what to do; only a real miss needs
            // its own line.
            Text {
                anchors.centerIn: parent
                width: parent.width - 40
                visible: input.text.trim() !== "" && root.visibleResults.length === 0
                text: "No matches"
                color: Theme.m3OnSurfaceVariant
                font.family: Theme.font
                font.pixelSize: Theme.bodySize
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                opacity: visible ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Motion.fast } }
            }
        }

        Item {
            id: footer
            width: parent.width
            height: Theme.controlHeight

            Rectangle {
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: 1
                color: Theme.glassBorder
            }

            Text {
                anchors { left: parent.left; leftMargin: Theme.spaceMedium; verticalCenter: parent.verticalCenter }
                text: "\u2191\u2193 move    \u21b5 open    tab next    esc close"
                color: Theme.m3OnSurfaceVariant
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
            }

            Text {
                anchors { right: parent.right; rightMargin: Theme.spaceMedium; verticalCenter: parent.verticalCenter }
                visible: footer.width >= 540
                text: "> command   t theme   w wallpaper   s settings"
                color: Theme.m3OnSurfaceVariant
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
            }
        }
    }
}
