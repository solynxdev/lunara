import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    Loader {
        id: session
        active: false
        source: "LunaraShell.qml"
        onStatusChanged: if (status === Loader.Error) Qt.exit(1)
    }

    Process {
        running: true
        command: ["python3", Quickshell.shellPath("scripts/lunara-instance.py"),
            "claim", String(Quickshell.processId)]
        onExited: (code, status) => {
            if (code === 0 && status === 0) {
                session.active = true;
            } else {
                console.warn(code === 2 ? "Lunara is already running." : "Lunara could not claim its session.");
                Qt.exit(code === 2 ? 0 : 1);
            }
        }
    }
}
