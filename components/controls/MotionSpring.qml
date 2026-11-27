import "../.."
import QtQuick

QtObject {
    id: root

    property vector4d target: Qt.vector4d(0, 0, 0, 0)
    property real response: Motion.panelResponse
    property real dampingRatio: 1
    property real tolerance: 0.25
    property bool tracking: false
    readonly property bool reducedMotion: Config.reduceMotion
    onReducedMotionChanged: updateTarget()

    property vector4d position
    property vector4d velocity
    property vector4d lastSample
    signal settled()
    readonly property bool moving: !tracking && clock.running
    readonly property real frequency: 2 * Math.PI / response
    readonly property real damping: frequency * dampingRatio
    readonly property real oscillation: frequency * Math.sqrt(Math.max(0, 1 - dampingRatio * dampingRatio))

    property bool ready: false
    onTargetChanged: updateTarget()
    onTrackingChanged: {
        lastSample = position;
        updateTarget();
    }
    Component.onCompleted: {
        ready = true;
        snap();
    }

    function snap() {
        velocity = Qt.vector4d(0, 0, 0, 0);
        position = target;
        lastSample = target;
        clock.stop();
    }

    function updateTarget() {
        if (!ready)
            return;
        if (reducedMotion && !tracking) {
            snap();
            settled();
            return;
        }
        if (tracking)
            position = target;
        const displacement = tracking ? position.minus(lastSample) : position.minus(target);
        if (!clock.running && displacement.length() > 0)
            clock.start();
    }

    function carryVelocity(value) {
        if (reducedMotion && !tracking)
            return;
        velocity = value;
        if (!tracking && !moving)
            clock.start();
    }

    function advance(seconds) {
        if (seconds <= 0)
            return;
        if (tracking) {
            const delta = position.minus(lastSample);
            lastSample = position;
            const retain = Math.exp(-2 * frequency * seconds);
            velocity = velocity.times(retain).plus(delta.times((1 - retain) / seconds));
            if (delta.length() === 0 && velocity.length() <= frequency * tolerance)
                snap();
            return;
        }
        const offset = position.minus(target);
        const decay = Math.exp(-damping * seconds);
        const phase = oscillation * seconds;
        // Closed-form mass–spring solution. The limits at critical damping are 1 and t.
        const c = Math.cos(phase);
        const s = oscillation > 0 ? Math.sin(phase) / oscillation : seconds;
        const next = offset.times(decay * (c + damping * s)).plus(velocity.times(decay * s));
        const speed = offset.times(-decay * frequency * frequency * s)
            .plus(velocity.times(decay * (c - damping * s)));

        if (next.length() <= tolerance && speed.length() <= frequency * tolerance) {
            snap();
            settled();
            return;
        }
        velocity = speed;
        position = target.plus(next);
    }

    property FrameAnimation frameClock: FrameAnimation {
        id: clock
        onTriggered: root.advance(frameTime)
    }
}
