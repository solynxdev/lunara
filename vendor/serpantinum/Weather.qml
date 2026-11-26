pragma Singleton
import Quickshell
import QtQuick
import "../.." as Lunara

Singleton {
    readonly property var data: Lunara.CanvasData.weather
    readonly property bool isReady: true
    readonly property bool isLoading: Lunara.CanvasData.weatherLoading
    readonly property string currentTemp: Lunara.CanvasData.temperature === null ? "" : String(Lunara.CanvasData.temperature)
    readonly property string currentIcon: Lunara.CanvasData.weatherIcon
    readonly property string currentHex: ""
}
