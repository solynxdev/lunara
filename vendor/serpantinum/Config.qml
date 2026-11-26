pragma Singleton
import Quickshell
import "../.." as Lunara

Singleton {
    readonly property var rawSettings: ({ bar: { time: { format: Lunara.Config.clockFormat } } })
    function getSetting(key, fallback) { return rawSettings[key] ?? fallback; }
}
