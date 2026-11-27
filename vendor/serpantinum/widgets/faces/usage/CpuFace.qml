import QtQuick
import Quickshell
import "../../../reusables"
import "../../../"

UsageFaceBase {
    id: root

    property bool gpu: false
    readonly property real utilization: gpu ? SysData.gpu : SysData.cpu

    readonly property var blurBackdrop: usage.blurBackdrop

    property real rawCpu: isNaN(utilization) ? 0.0 : utilization / 100.0
    property real cpuUsage: rawCpu
    Behavior on cpuUsage { enabled: root.visible; NumberAnimation { duration: 800; easing.type: Easing.OutQuint } }

    SystemUsageCard {
        id: usage
        anchors.fill: parent
        blurred: true
        bgOpacity: ThemeBackend.elementOpacity
        value: root.cpuUsage
        colorBase: ThemeBackend.surface0
        colorFill: Qt.lighter(ThemeBackend.mauve, 1.35)
        icon: root.gpu ? "\uf26c" : String.fromCodePoint(0xF035B)
        title: root.gpu ? "GPU" : I18n.t("quickactions.systemusage.cpu")
        valueText: root.gpu && isNaN(root.utilization) ? "—" : Math.round(root.cpuUsage * 100) + "%"
        isLive: root.visible
        compact: root.compactMode
        scaleFunc: Scaler.s
    }
}
