pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property var configuration: ({ online: false, writable: false, existing: [], managed: [], path: "" })
    property string status: ""
    readonly property bool busy: process.running

    function run(operation, value = {}) {
        if (busy)
            return;
        status = operation === "list" ? "Reading Hyprland bindings…" : "Applying shortcut…";
        process.operation = operation;
        process.data = JSON.stringify(value);
        process.running = true;
    }

    Process {
        id: process
        property string operation: ""
        property string data: "{}"
        command: ["python3", Quickshell.shellPath("scripts/hypr-keybinds.py"), operation, data]
        stdout: StdioCollector { id: output }
        stderr: StdioCollector { id: diagnostics }
        onExited: code => {
            if (code !== 0) {
                root.status = diagnostics.text.trim() || "Hyprland shortcut operation failed.";
                return;
            }
            try {
                root.configuration = JSON.parse(output.text);
                root.status = operation === "list" ? (root.configuration.online ? "" : "Hyprland is unavailable.")
                    : "Hyprland shortcuts updated.";
            } catch (error) {
                root.status = "Could not read the Hyprland shortcut list.";
            }
        }
    }
}
