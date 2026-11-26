import "../.."
import QtQuick

Matrix4x4 {
    id: root

    required property Item subject
    required property point sample
    property bool dragging: false
    property real angle: 0
    property point grab: Qt.point(0.5, 0.5)
    property point goal: Qt.point(0, 0)

    onSampleChanged: {
        if (dragging)
            goal = sample;
    }
    onDraggingChanged: {
        if (dragging) {
            goal = sample;
            body.snap();
        }
    }

    property MotionSpring spring: MotionSpring {
        id: body
        target: Qt.vector4d(root.goal.x, root.goal.y, 0, 0)
        response: 0.27
        dampingRatio: 0.57
    }

    matrix: {
        const radians = angle * Math.PI / 180;
        const c = Math.cos(radians), s = Math.sin(radians);
        const dx = goal.x - body.position.x, dy = goal.y - body.position.y;
        const width = Math.max(1, subject.width), height = Math.max(1, subject.height);
        const pivotX = grab.x * width, pivotY = grab.y * height;
        const bendX = Util.clamp((dx * c + dy * s) / width, -0.09, 0.09);
        const bendY = Util.clamp((-dx * s + dy * c) / height, -0.09, 0.09);
        const px = bendX / width, py = bendY / height;
        const xy = -bendX * 0.6, yx = -bendY * 0.6;
        const pivot = px * pivotX + py * pivotY;
        return Qt.matrix4x4(1 + pivotX * px, xy + pivotX * py, 0, -xy * pivotY - pivotX * pivot,
            yx + pivotY * px, 1 + pivotY * py, 0, -yx * pivotX - pivotY * pivot,
            0, 0, 1, 0,
            px, py, 0, 1 - px * pivotX - py * pivotY);
    }
}
