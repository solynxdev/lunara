pragma Singleton
import Quickshell
import "../.." as Lunara

Singleton {
    readonly property bool isVisible: Lunara.Ui.desktopMenuOpen
}
