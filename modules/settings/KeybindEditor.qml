pragma ComponentBehavior: Bound
import "../.."
import Quickshell
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

Flickable {
    id: root
    readonly property real preferredContentWidth: 730
    property var selected: null
    property bool recording: false
    property string chord: ""
    property string kind: "app"
    property string appId: ""
    property string appName: ""
    property bool pickingApp: false
    readonly property var availableApps: pickingApp ? DesktopEntries.applications.values.filter(app => !app.noDisplay
        && (app.name + " " + app.id).toLowerCase().includes(appSearch.text.trim().toLowerCase())) : []
    readonly property var actionKinds: [
        { value: "app", label: "Open app" }, { value: "command", label: "Command or script" },
        { value: "dispatcher", label: "Hyprland action" }, { value: "shortcut", label: "Send shortcut" },
        { value: "submap", label: "Switch submap" }, { value: "sequence", label: "Sequence" },
        { value: "lua", label: "Custom Lua" }
    ]
    readonly property var bindings: {
        const query = search.text.trim().toLowerCase();
        return Keybinds.configuration.managed.concat(Keybinds.configuration.existing).filter(bind =>
            [bind.combo, bind.name, bind.description, bind.mode, bind.dispatcher, bind.source?.text]
                .filter(Boolean).join(" ").toLowerCase().includes(query));
    }
    readonly property var dispatcherPresets: [
        { label: "Close active window", value: "hl.dsp.window.close()" },
        { label: "Toggle floating", value: 'hl.dsp.window.float({ action = "toggle" })' },
        { label: "Toggle fullscreen", value: 'hl.dsp.window.fullscreen({ action = "toggle" })' },
        { label: "Focus workspace 1", value: "hl.dsp.focus({ workspace = 1 })" },
        { label: "Focus window to the right", value: 'hl.dsp.focus({ direction = "r" })' }
    ]

    contentWidth: width
    contentHeight: page.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    Controls.ScrollBar.vertical: EdgeScrollbar {}
    Component.onCompleted: Keybinds.run("list")
    Component.onDestruction: Ui.capturingKeys = false
    onRecordingChanged: {
        Ui.capturingKeys = recording;
        if (recording)
            catcher.forceActiveFocus();
    }

    function actionLabel(bind) {
        if (bind.name || bind.description)
            return bind.name || bind.description;
        if (bind.source?.command)
            return bind.source.command;
        const dispatcher = bind.dispatcher || "";
        if (dispatcher.startsWith("function:"))
            return "Lua function";
        const match = dispatcher.match(/^HL\.Dispatcher\((.*)\)$/);
        return match ? match[1].replace(/_/g, " ") : dispatcher;
    }

    function choose(bind) {
        if (Keybinds.busy)
            return;
        selected = bind;
        recording = false;
        chord = bind?.combo || "";
        nameField.text = bind?.name || bind?.description || "";
        modeField.text = bind?.mode || "";
        kind = bind?.kind || (bind?.source?.command ? "command" : "app");
        payload.text = bind?.value || bind?.source?.command || "";
        targetField.text = bind?.target || "";
        appId = bind?.kind === "app" ? bind.value : "";
        appName = appId;
        appSearch.text = "";
        pickingApp = false;
    }

    function chordFor(event) {
        const names = {
            [Qt.Key_Space]: "SPACE", [Qt.Key_Return]: "RETURN", [Qt.Key_Enter]: "RETURN",
            [Qt.Key_Tab]: "TAB", [Qt.Key_Backspace]: "BACKSPACE", [Qt.Key_Delete]: "DELETE",
            [Qt.Key_Left]: "LEFT", [Qt.Key_Right]: "RIGHT", [Qt.Key_Up]: "UP", [Qt.Key_Down]: "DOWN",
            [Qt.Key_Home]: "HOME", [Qt.Key_End]: "END", [Qt.Key_PageUp]: "PAGE_UP",
            [Qt.Key_PageDown]: "PAGE_DOWN", [Qt.Key_Print]: "PRINT", [Qt.Key_Insert]: "INSERT",
            [Qt.Key_Comma]: "COMMA", [Qt.Key_Period]: "PERIOD", [Qt.Key_Minus]: "MINUS",
            [Qt.Key_Equal]: "EQUAL", [Qt.Key_Slash]: "SLASH", [Qt.Key_Backslash]: "BACKSLASH",
            [Qt.Key_Semicolon]: "SEMICOLON", [Qt.Key_Apostrophe]: "APOSTROPHE",
            [Qt.Key_QuoteLeft]: "GRAVE", [Qt.Key_BracketLeft]: "BRACKETLEFT", [Qt.Key_BracketRight]: "BRACKETRIGHT"
        };
        let key = names[event.key];
        if (!key && ((event.key >= Qt.Key_A && event.key <= Qt.Key_Z) || (event.key >= Qt.Key_0 && event.key <= Qt.Key_9)))
            key = String.fromCharCode(event.key);
        if (!key && event.key >= Qt.Key_F1 && event.key <= Qt.Key_F35)
            key = "F" + (event.key - Qt.Key_F1 + 1);
        if (!key)
            return "";
        const parts = [];
        if (event.modifiers & Qt.MetaModifier) parts.push("SUPER");
        if (event.modifiers & Qt.ControlModifier) parts.push("CTRL");
        if (event.modifiers & Qt.AltModifier) parts.push("ALT");
        if (event.modifiers & Qt.ShiftModifier) parts.push("SHIFT");
        return parts.concat([key]).join(" + ");
    }

    Item {
        id: catcher
        width: 1
        height: 1
        Keys.onPressed: event => {
            if (!root.recording)
                return;
            event.accepted = true;
            if (event.key === Qt.Key_Escape) {
                root.recording = false;
                return;
            }
            const result = root.chordFor(event);
            if (result && !event.isAutoRepeat) {
                root.chord = result;
                root.recording = false;
            }
        }
    }

    ColumnLayout {
        id: page
        width: Math.max(0, root.width - Theme.spaceMedium)
        spacing: Theme.spaceMedium

        RowLayout {
            Layout.fillWidth: true
            Field { id: search; Layout.fillWidth: true; placeholderText: "Find a shortcut" }
            CanvasButton { text: "Refresh"; enabled: !Keybinds.busy; onClicked: Keybinds.run("list") }
            CanvasButton { text: "New shortcut"; primary: true; onClicked: root.choose(null) }
        }

        Text {
            Layout.fillWidth: true
            text: Keybinds.configuration.path
            color: Theme.m3OnSurfaceVariant
            font.family: Theme.monoFont
            font.pixelSize: Theme.captionSize
            elide: Text.ElideMiddle
        }

        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(180, contentHeight)
            model: root.bindings
            clip: true
            spacing: Theme.spaceXSmall
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: EdgeScrollbar {}
            delegate: CanvasButton {
                required property var modelData
                width: ListView.view.width
                text: modelData.combo + "   ·   " + root.actionLabel(modelData) + (modelData.mode ? "  [" + modelData.mode + "]" : "")
                checked: root.selected === modelData
                onClicked: root.choose(modelData)
            }
        }

        GlassCard {
            Layout.fillWidth: true
            implicitHeight: form.implicitHeight + 2 * Theme.spaceMedium
            color: Theme.m3SurfaceHigh

            ColumnLayout {
                id: form
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.spaceMedium
                spacing: Theme.gap

                Text {
                    text: root.selected ? "Edit shortcut" : "New shortcut"
                    font.family: Theme.font
                    font.pixelSize: Theme.titleSize
                    font.weight: Theme.weightSemibold
                    color: Theme.m3OnSurface
                }

                Text {
                    visible: !!root.selected?.source && !root.selected?.id
                    Layout.fillWidth: true
                    text: visible ? root.selected.source.path + ":" + root.selected.source.line + "\n" + root.selected.source.text : ""
                    font.family: Theme.monoFont
                    font.pixelSize: Theme.captionSize
                    color: Theme.m3OnSurfaceVariant
                    wrapMode: Text.WrapAnywhere
                }

                RowLayout {
                    Layout.fillWidth: true
                    Field { id: nameField; Layout.fillWidth: true; placeholderText: "Name" }
                    Field {
                        id: chordField
                        Layout.fillWidth: true
                        placeholderText: "SUPER + D"
                        Accessible.name: "Shortcut"
                        text: root.chord
                        onTextEdited: root.chord = text
                    }
                    CanvasButton {
                        text: root.recording ? "Press keys…" : "Record"
                        glyph: "\uf11c"
                        onClicked: root.recording = !root.recording
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Picker {
                        Layout.fillWidth: true
                        model: root.actionKinds
                        textRole: "label"
                        currentIndex: root.actionKinds.findIndex(option => option.value === root.kind)
                        onActivated: index => {
                            root.kind = root.actionKinds[index].value;
                            payload.text = "";
                        }
                        Accessible.name: "Action type"
                        palette.button: Theme.m3SecondaryContainer
                        palette.buttonText: Theme.m3OnSecondaryContainer
                        palette.base: Theme.m3SurfaceHigh
                        palette.text: Theme.m3OnSurface
                        palette.highlight: Theme.m3Primary
                        palette.highlightedText: Theme.m3OnPrimary
                    }
                    Field {
                        id: modeField
                        Layout.fillWidth: true
                        placeholderText: "Global or submap name"
                        Accessible.name: "Shortcut submap"
                    }
                }

                CanvasButton {
                    visible: root.kind === "app"
                    text: root.appName || "Choose an app"
                    glyph: "\uf002"
                    onClicked: {
                        root.pickingApp = !root.pickingApp;
                        if (root.pickingApp)
                            appSearch.forceActiveFocus();
                    }
                }
                Field {
                    id: appSearch
                    visible: root.kind === "app" && root.pickingApp
                    Layout.fillWidth: true
                    placeholderText: "Search installed apps"
                }
                ListView {
                    visible: appSearch.visible
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(160, contentHeight)
                    model: root.availableApps
                    clip: true
                    Controls.ScrollBar.vertical: EdgeScrollbar {}
                    delegate: CanvasButton {
                        required property var modelData
                        width: ListView.view.width
                        text: modelData.name
                        onClicked: {
                            root.appName = modelData.name;
                            root.appId = modelData.id;
                            root.pickingApp = false;
                        }
                    }
                }

                Picker {
                    visible: root.kind === "dispatcher"
                    Layout.fillWidth: true
                    model: root.dispatcherPresets
                    textRole: "label"
                    displayText: "Choose a common dispatcher"
                    palette.button: Theme.m3SecondaryContainer
                    palette.buttonText: Theme.m3OnSecondaryContainer
                    palette.base: Theme.m3SurfaceHigh
                    palette.text: Theme.m3OnSurface
                    palette.highlight: Theme.m3Primary
                    palette.highlightedText: Theme.m3OnPrimary
                    onActivated: index => payload.text = root.dispatcherPresets[index].value
                }

                Controls.TextArea {
                    id: payload
                    visible: root.kind !== "app"
                    Layout.fillWidth: true
                    Layout.preferredHeight: ["lua", "sequence"].includes(root.kind) ? 104 : Theme.controlHeight
                    placeholderText: ({
                        command: "Command or path to script",
                        dispatcher: "hl.dsp.window.close()",
                        shortcut: "CTRL + T",
                        submap: "Submap name, or reset",
                        sequence: "One hl.dsp expression per line",
                        lua: "Lua function body"
                    })[root.kind] || ""
                    wrapMode: TextEdit.WrapAnywhere
                    font.family: Theme.monoFont
                    color: Theme.m3OnSurface
                    placeholderTextColor: Theme.m3OnSurfaceVariant
                    background: Rectangle { radius: Theme.radiusSm; color: Theme.glassInset }
                }

                Field {
                    id: targetField
                    visible: root.kind === "shortcut"
                    Layout.fillWidth: true
                    placeholderText: "Optional Hyprland window selector"
                }

                Text {
                    Layout.fillWidth: true
                    text: !Keybinds.configuration.writable ? "Editing requires an active Hyprland Lua configuration."
                        : root.selected?.duplicates > 1 ? "Several actions share this chord. Edit their source to keep their order."
                        : Keybinds.status
                    visible: text !== ""
                    wrapMode: Text.WordWrap
                    color: Theme.m3OnSurfaceVariant
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                }

                RowLayout {
                    Layout.fillWidth: true
                    CanvasButton {
                        text: "Remove"
                        visible: !!root.selected?.id
                        enabled: !Keybinds.busy && Keybinds.configuration.online
                        onClicked: {
                            const id = root.selected.id;
                            root.choose(null);
                            Keybinds.run("delete", {id});
                        }
                    }
                    Item { Layout.fillWidth: true }
                    CanvasButton {
                        text: "Apply shortcut"
                        primary: true
                        enabled: !Keybinds.busy && Keybinds.configuration.online && Keybinds.configuration.writable
                            && !(root.selected?.duplicates > 1) && root.chord.trim() !== ""
                            && (root.kind === "app" ? root.appId !== "" : payload.text.trim() !== "")
                        onClicked: Keybinds.run("save", {
                            id: root.selected?.id,
                            original: root.selected && !root.selected.id ? { combo: root.selected.combo, mode: root.selected.mode } : null,
                            combo: root.chord, mode: modeField.text, name: nameField.text, kind: root.kind,
                            value: root.kind === "app" ? root.appId : payload.text, target: targetField.text
                        })
                    }
                }
            }
        }
    }

    Connections {
        target: Keybinds
        function onConfigurationChanged() {
            const applied = Keybinds.configuration.applied;
            const updated = applied ? Keybinds.configuration.managed.find(bind => bind.id === applied) : null;
            if (updated)
                root.choose(updated);
        }
    }

    component Picker: Controls.ComboBox {
        id: control

        implicitHeight: Theme.controlHeight
        leftPadding: Theme.spaceSmall
        rightPadding: Theme.spaceLarge + Theme.gap
        contentItem: Text {
            text: control.displayText
            color: Theme.m3OnSecondaryContainer
            font.family: Theme.font
            font.pixelSize: Theme.bodySize
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        indicator: Text {
            anchors.right: parent.right
            anchors.rightMargin: Theme.spaceSmall
            anchors.verticalCenter: parent.verticalCenter
            text: "\uf078"
            color: Theme.m3OnSecondaryContainer
            font.family: Theme.iconFont
            font.pixelSize: Theme.captionSize
        }
        background: Rectangle {
            radius: height / 2
            color: Theme.m3SecondaryContainer
            border.color: Theme.m3Primary
            border.width: control.visualFocus ? 1 : 0
        }
    }

    component Field: Controls.TextField {
        font.family: Theme.font
        font.pixelSize: Theme.bodySize
        color: Theme.m3OnSurface
        placeholderTextColor: Theme.m3OnSurfaceVariant
        padding: Theme.spaceSmall
        implicitHeight: Theme.controlHeight
        background: Rectangle { radius: Theme.radiusSm; color: Theme.glassInset }
    }
}
