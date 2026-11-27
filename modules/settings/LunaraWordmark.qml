import "../.."
import "../../assets/sddm/lunara" as Art
import QtQuick

Item {
    id: root

    implicitWidth: 360
    implicitHeight: wordmark.implicitHeight + Theme.spaceSmall
    Accessible.role: Accessible.Graphic
    Accessible.name: "lunara"

    property real drift: 0

    SequentialAnimation on drift {
        running: root.visible && !Config.reduceMotion
        loops: Animation.Infinite
        NumberAnimation { to: 1; duration: 1400; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0; duration: 1400; easing.type: Easing.InOutSine }
    }

    Art.LunaraMark {
        id: wordmark
        anchors.centerIn: parent
        font.pixelSize: Math.min(16, Math.max(5, Math.floor(root.width / 26)))
        color: Theme.m3Primary
        transform: Translate { y: Config.reduceMotion ? 0 : -2 * root.drift }
    }
}
