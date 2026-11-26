import "../.."
import QtQuick

MotionStretch {
    id: root

    required property Item subject
    property point samplePosition: Qt.point(subject.x + offset.x, subject.y + offset.y)
    property real axisRotation: subject.rotation
    origin: Qt.point(subject.width / 2, subject.height / 2)
    velocity: {
        const angle = root.axisRotation * Math.PI / 180;
        const c = Math.cos(angle);
        const s = Math.sin(angle);
        return Qt.point(c * tracker.velocity.x + s * tracker.velocity.y,
            c * tracker.velocity.y - s * tracker.velocity.x);
    }

    property MotionSpring tracker: MotionSpring {
        target: Qt.vector4d(root.samplePosition.x, root.samplePosition.y, 0, 0)
        tracking: true
    }
}
