pragma Singleton
import Quickshell
import QtQuick
import "../.." as Lunara

Singleton {
    readonly property date now: clock.date
    readonly property string time: Qt.formatTime(now, Lunara.Config.clockFormat)
    readonly property bool hasSeconds: Lunara.Config.clockShowSeconds
    readonly property bool is12Hour: !Lunara.Config.clock24Hour
    readonly property string hour: Qt.formatTime(now, is12Hour ? "hh AP" : "HH").split(" ")[0]
    readonly property string minute: Qt.formatTime(now, "mm")

    SystemClock {
        id: clock
        precision: Lunara.Config.clockShowSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }
}
