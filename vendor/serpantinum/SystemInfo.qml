pragma Singleton
import Quickshell
import Quickshell.Services.UPower

Singleton {
    readonly property bool isDesktop: !UPower.displayDevice?.isLaptopBattery
    readonly property string username: Quickshell.env("USER") || ""
    readonly property string avatarPath: ""
}
