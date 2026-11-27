import "../.."
import "../../assets/sddm/lunara" as Art
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    implicitWidth: wordmark.implicitWidth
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

    RowLayout {
        id: wordmark
        anchors.centerIn: parent
        spacing: Theme.spaceMedium
        Art.LunaraMark {
            font.pixelSize: Math.min(13, Math.max(7, Math.floor(root.width / 32)))
            color: Theme.m3Primary
            transform: Translate { y: Config.reduceMotion ? 0 : -2 * root.drift }
        }
        Text {
            text: "lunara"
            color: Theme.m3OnSurface
            font.family: Theme.monoFont
            font.pixelSize: Theme.titleSize
            font.weight: Font.DemiBold
        }
    }
}
