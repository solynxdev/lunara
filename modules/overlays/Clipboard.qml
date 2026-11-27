import Quickshell
import "../.."
import Quickshell.Io
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

// cliphist browser, hosted inside the island. cliphist already stores text and
// images; Lunara only needs to list, filter, copy, and wipe, so no second
// clipboard daemon is spawned. The card height follows the list.
Item {
    id: root

    property string screenName: ""
    property var entries: []
    property bool loaded: false
    property bool wiping: false
    property string errorMessage: ""
    property string copyId: ""
    property string filter: ""

    readonly property real preferredWidth: 600
    // List height is written by the list itself when its content settles.
    // Referencing the ListView id from a root binding fails during component
    // construction ("list is not defined") and the binding then never updates.
    property real listHeight: 96
    readonly property real preferredHeight: Math.max(300, 131 + root.listHeight)

    readonly property var visibleEntries: {
        const query = root.filter.trim().toLowerCase();
        if (query === "")
            return root.entries;
        return root.entries.filter((entry) =>
            String(entry.preview).toLowerCase().indexOf(query) >= 0);
    }


    function parseList(text) {
        const lines = String(text || "").split("\n");
        const result = [];
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (line.trim() === "")
                continue;
            const tab = line.indexOf("\t");
            const id = tab >= 0 ? line.slice(0, tab) : line;
            const preview = tab >= 0 ? line.slice(tab + 1) : line;
            if (/^\d+$/.test(id))
                result.push({ id: id, preview: preview });
        }
        root.entries = result;
        root.loaded = true;
    }

    function reload() {
        if (listProcess.running)
            return;
        root.loaded = false;
        root.errorMessage = "";
        listProcess.running = true;
    }

    function copy(entry) {
        if (!entry || copyProcess.running)
            return;
        root.copyId = entry.id;
        root.errorMessage = "";
        copyProcess.running = true;
    }

    function wipe() {
        if (wipeProcess.running)
            return;
        if (!root.wiping) {
            root.wiping = true;
            wipeTimer.restart();
            return;
        }
        root.wiping = false;
        wipeTimer.stop();
        wipeProcess.running = true;
    }

    Component.onCompleted: {
        root.wiping = false;
        refreshTimer.restart();
        Qt.callLater(() => search.forceActiveFocus());
    }

    Timer {
        id: refreshTimer
        interval: 40
        onTriggered: root.reload()
    }

    Timer {
        id: wipeTimer
        interval: 3000
        onTriggered: root.wiping = false
    }

    Process {
        id: listProcess
        command: ["sh", "-c", "command -v cliphist >/dev/null && command -v wl-copy >/dev/null || exit 127; exec cliphist list"]
        stdout: StdioCollector { id: listOutput }
        stderr: StdioCollector { id: listError }
        onExited: (code) => {
            if (code === 0) {
                root.parseList(listOutput.text);
            } else if (listError.text.includes("please store something first")) {
                root.parseList("");
            } else {
                root.loaded = true;
                root.entries = [];
                root.errorMessage = code === 127 ? "Install cliphist and wl-clipboard to use history."
                    : "Could not read clipboard history.";
            }
        }
    }

    Process {
        id: copyProcess
        command: ["bash", "-o", "pipefail", "-c", "cliphist decode \"$1\" | wl-copy", "_", root.copyId]
        onExited: (code) => {
            if (code === 0) {
                Ui.closeClipboard();
                Ui.showToast("Copied to clipboard");
            } else {
                root.errorMessage = "Could not copy this item.";
            }
        }
    }

    Process {
        id: wipeProcess
        command: ["cliphist", "wipe"]
        onExited: (code) => {
            if (code === 0) {
                root.errorMessage = "";
                root.reload();
            } else {
                root.errorMessage = "Could not clear clipboard history.";
            }
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: Theme.spaceMedium
        spacing: Theme.gap

        RowLayout {
            width: parent.width
            height: Theme.controlHeight
            spacing: Theme.gap

            Text {
                Layout.alignment: Qt.AlignVCenter
                text: "Clipboard"
                color: Theme.m3OnSurface
                font.family: Theme.font
                font.pixelSize: Theme.titleSize
                font.weight: Theme.weightMedium
            }

            Text {
                Layout.alignment: Qt.AlignVCenter
                visible: root.entries.length > 0
                text: root.entries.length + " items"
                color: Theme.m3OnSurfaceVariant
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
            }

            Item { Layout.fillWidth: true }

            CanvasButton {
                text: root.wiping ? "Confirm clear" : "Clear history"
                destructive: root.wiping
                enabled: root.entries.length > 0 && !wipeProcess.running
                onClicked: root.wipe()
            }
            CanvasButton {
                glyph: "\uf00d"
                quiet: true
                Accessible.name: "Close clipboard"
                onClicked: Ui.closeClipboard()
            }
        }

        Text {
            visible: root.errorMessage !== ""
            text: root.errorMessage
            color: Theme.m3Error
            font.family: Theme.font
            font.pixelSize: Theme.labelSize
        }

        SurfaceInput {
            id: search
            width: parent.width
            glyph: "\uf002"
            placeholderText: "Filter clipboard history"
            onTextChanged: {
                root.filter = text;
                list.currentIndex = 0;
            }
            onAccepted: root.copy(root.visibleEntries[list.currentIndex])
            Keys.onDownPressed: {
                if (list.count > 0)
                    list.currentIndex = Math.min(list.count - 1, list.currentIndex + 1);
            }
            Keys.onUpPressed: list.currentIndex = Math.max(0, list.currentIndex - 1)
            Keys.onEscapePressed: Ui.closeClipboard()
        }

        Item {
            width: parent.width
            height: root.listHeight
            clip: true

            ListView {
                id: list

                Controls.ScrollBar.vertical: EdgeScrollbar {}
                anchors.fill: parent
                model: root.visibleEntries
                spacing: Theme.spaceXSmall
                reuseItems: true
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                visible: root.visibleEntries.length > 0

                onContentHeightChanged: root.listHeight = Math.max(96,
                    Math.min(420, contentHeight))

                delegate: GlassCard {
                    id: row
                    required property var modelData
                    required property int index

                    width: ListView.view.width
                    height: Theme.controlHeight
                    color: row.ListView.isCurrentItem ? Theme.m3SecondaryContainer
                        : rowArea.containsMouse ? Theme.glassPanelHover : Theme.glassPanel

                    Behavior on color { ColorAnimation { duration: Motion.fast } }

                    Text {
                        anchors {
                            left: parent.left; leftMargin: Theme.spaceSmall
                            right: parent.right; rightMargin: Theme.spaceSmall
                            verticalCenter: parent.verticalCenter
                        }
                        text: String(row.modelData.preview || "").replace(/\s+/g, " ").trim()
                        color: row.ListView.isCurrentItem ? Theme.m3OnSecondaryContainer : Theme.m3OnSurface
                        font.family: Theme.font
                        font.pixelSize: Theme.bodySize
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    TouchArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        actionName: "Copy " + String(row.modelData.preview || "clipboard item").slice(0, 80)
                        onClicked: root.copy(row.modelData)
                        onKeyboardActivated: root.copy(row.modelData)
                    }
                }
            }

            Item {
                anchors.centerIn: parent
                width: parent.width - 40
                height: emptyColumn.implicitHeight
                visible: root.visibleEntries.length === 0

                Column {
                    id: emptyColumn
                    anchors.centerIn: parent
                    spacing: Theme.gap

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "\uf0ea"
                        color: Theme.m3OnSurfaceVariant
                        font.family: Theme.iconFont
                        font.pixelSize: Theme.titleSize
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.errorMessage ? "History unavailable" : root.loaded ? (root.filter ? "No matching items" : "Nothing copied yet") : "Reading history…"
                        color: Theme.m3OnSurface
                        font.family: Theme.font
                        font.pixelSize: Theme.bodySize
                        font.weight: Font.Medium
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.loaded && !root.errorMessage
                            ? (root.filter ? "Try a different search." : "Text and images appear here after copying.")
                            : ""
                        color: Theme.m3OnSurfaceVariant
                        font.family: Theme.font
                        font.pixelSize: Theme.captionSize
                    }
                }
            }
        }

        Text {
            width: parent.width
            text: root.wiping
                ? "Click again to wipe every entry."
                : "Click an entry to copy it. Escape closes."
            color: root.wiping ? Theme.m3Error : Theme.m3OnSurfaceVariant
            font.family: Theme.font
            font.pixelSize: Theme.captionSize
            elide: Text.ElideRight
        }
    }
}
