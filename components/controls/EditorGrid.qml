import "../.."
import QtQuick

Item {
    id: root

    property bool showGrid: false
    property real step: 20
    property point guide: Qt.point(-1, -1)

    Canvas {
        id: grid
        anchors.fill: parent
        opacity: root.showGrid ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast } }

        readonly property color lineColor: Qt.alpha(Theme.m3OnSurface, 0.22)
        onLineColorChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.strokeStyle = lineColor;
            ctx.lineWidth = 1;
            ctx.beginPath();
            for (let x = root.step; x < width; x += root.step) {
                ctx.moveTo(x + 0.5, 0);
                ctx.lineTo(x + 0.5, height);
            }
            for (let y = root.step; y < height; y += root.step) {
                ctx.moveTo(0, y + 0.5);
                ctx.lineTo(width, y + 0.5);
            }
            ctx.stroke();
        }
    }

    Rectangle {
        x: root.guide.x
        width: 1
        height: parent.height
        color: Theme.m3Primary
        visible: root.guide.x >= 0
    }

    Rectangle {
        y: root.guide.y
        height: 1
        width: parent.width
        color: Theme.m3Primary
        visible: root.guide.y >= 0
    }
}
