pragma Singleton
import Quickshell
import QtQuick

Singleton {
    readonly property string serpantinumDir: Quickshell.shellPath("")
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/lunara"
}
