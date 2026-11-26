pragma Singleton
import Quickshell
import "../.." as Lunara

Singleton {
    readonly property string city: Lunara.Config.weatherLabel
}
