import "../.."
import QtQuick

ShaderEffect {
    id: root

    property rect desktop: Qt.rect(0, 0, 0, 0)
    property point position: Qt.point(0, 0)
    property real angle: 0
    property real seed: 0
    property bool overlay: false
    property var job: null

    property real progress: 0
    property real transitionType: 0
    property vector2d itemSize: desktop.width > 0 ? Qt.vector2d(desktop.width, desktop.height) : localSize
    property vector2d localSize: Qt.vector2d(width, height)
    property vector2d outputOffset: desktop.width > 0
        ? Qt.vector2d(position.x - desktop.x, position.y - desktop.y) : Qt.vector2d(0, 0)
    property vector2d origin: job?.screens.length > 1 ? job.origin
        : transitionType === 7 ? Qt.vector2d(0.5, 0.5)
        : Qt.vector2d(0.25 + (seed % 50) / 100, 0.3 + (seed % 40) / 100)
    property vector2d axisX: Qt.vector2d(Math.cos(angle), Math.sin(angle))
    property vector2d axisY: Qt.vector2d(-Math.sin(angle), Math.cos(angle))
    property vector4d params: Qt.vector4d(
        transitionType === 8 ? 80 : transitionType === 1 && job?.screens.length > 1 ? -1 : Math.floor(seed) % 2,
        job?.screens.length > 1 ? job.direction : Math.floor(seed) % 8, seed, overlay ? 1 : 0)
    property color tint: overlay ? Theme.m3Primary : "transparent"

    fragmentShader: Qt.resolvedUrl("../../assets/shaders/transitions/"
        + (transitionType < 10 ? "wallpaper_transition.frag.qsb" : "lunara_transition.frag.qsb"))
}
