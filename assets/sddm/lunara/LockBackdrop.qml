import QtQuick
import QtQuick.Effects

Item {
    id: root

    required property color baseColor
    required property color mantleColor
    property url wallpaper
    property bool themeBackdrop: false
    property real blur: 45
    property real dim: 55
    property real entry: 1
    property bool leaving: false
    property int exitDuration: 240

    Rectangle {
        anchors.fill: parent
        color: root.baseColor
    }

    Image {
        id: image
        anchors.fill: parent
        source: root.themeBackdrop ? "" : root.wallpaper
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: !root.themeBackdrop
        opacity: root.entry
        scale: 1 + (1 - root.entry) * 0.025
    }

    MultiEffect {
        anchors.fill: parent
        source: image
        visible: image.visible && image.status === Image.Ready && root.blur > 0
            && GraphicsInfo.api !== GraphicsInfo.Software
        opacity: root.entry
        blurEnabled: true
        blur: Math.max(0.02, root.blur / 100)
        blurMax: 64
        autoPaddingEnabled: false
    }

    Rectangle {
        anchors.fill: parent
        visible: root.themeBackdrop
        opacity: root.entry
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(root.mantleColor, 0.55) }
            GradientStop { position: 0.55; color: "transparent" }
            GradientStop { position: 1; color: Qt.alpha(root.baseColor, 0.65) }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: root.baseColor
        opacity: root.dim / (root.leaving ? 200 : 100)
        Behavior on opacity {
            NumberAnimation { duration: root.exitDuration; easing.type: Easing.InOutCubic }
        }
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.22) }
            GradientStop { position: 0.34; color: "transparent" }
            GradientStop { position: 0.72; color: "transparent" }
            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.3) }
        }
    }
}
