import "../.."
import QtQuick

Matrix4x4 {
    property point velocity: Qt.point(0, 0)
    property point origin: Qt.point(0, 0)
    property point offset: Qt.point(0, 0)
    property real amount: Motion.controlStretch
    property real fullSpeed: Motion.controlStretchSpeed
    readonly property real speed: Math.hypot(velocity.x, velocity.y)
    property real along: Motion.stretchFactor(speed, fullSpeed, amount)

    matrix: {
        const across = 1 / along;
        const directionX = speed > 0 ? velocity.x / speed : 1;
        const directionY = speed > 0 ? velocity.y / speed : 0;
        const difference = along - across;
        const xx = across + difference * directionX * directionX;
        const xy = difference * directionX * directionY;
        const yy = across + difference * directionY * directionY;
        const tx = offset.x + origin.x - xx * origin.x - xy * origin.y;
        const ty = offset.y + origin.y - xy * origin.x - yy * origin.y;
        return Qt.matrix4x4(xx, xy, 0, tx, xy, yy, 0, ty, 0, 0, 1, 0, 0, 0, 0, 1);
    }
}
