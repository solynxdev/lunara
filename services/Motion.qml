pragma Singleton
import Quickshell
import ".."
import QtQuick

// One place for every duration and easing curve. Components never hard-code a
// magic number: they read Motion.* so the whole shell can be retuned at once.
Singleton {
    readonly property int instant: 80
    readonly property int fast: 120
    readonly property int normal: 180
    readonly property int slow: 240
    readonly property int slower: 360
    readonly property int overlay: 220

    // Island-specific perceptual timings.
    readonly property int press: 65
    readonly property int release: 175
    readonly property real pressedScale: 0.975
    readonly property int hoverIntent: 110
    readonly property int hoverGrace: 160
    readonly property int islandMorph: 400
    readonly property int edgeDeparture: 145
    readonly property int edgeArrival: 265
    readonly property int wallpaper: 900
    readonly property int wallpaperReveal: 4000
    readonly property int dashboardOpen: 520
    readonly property int dashboardClose: 280
    readonly property int notificationIn: 280
    readonly property int notificationOut: 185
    readonly property int contentOut: 125
    readonly property int contentIn: 165
    readonly property int stagger: 10
    readonly property int osd: 1600

    // Lock. The surface is already up when the compositor maps it, so the intro
    // is a per-element settle (avatar, clock, date, field, media, power) rather
    // than one group fade. Unlock holds the surface while the content leaves.
    readonly property int lockStagger: 34
    readonly property int lockClockIn: 300
    readonly property int lockExit: 240
    readonly property int lockResultHold: 120
    readonly property int lockUnlock: lockResultHold + lockExit + 40
    readonly property int lockFocus: 180
    readonly property int lockMessage: 150
    readonly property int lockFlash: 700
    readonly property real lockRise: 7
    readonly property real lockRecedeOpacity: 0.5
    readonly property real lockRecedeScale: 0.97
    readonly property real lockLeaveScale: 0.96
    readonly property real lockPressScale: 0.94
    readonly property real lockMessageScale: 0.94
    readonly property real lockPopScale: 1.16

    readonly property real panelResponse: 0.32
    readonly property real gestureResponse: 0.29
    readonly property real controlResponse: 0.24
    readonly property real controlDamping: 0.84
    readonly property int velocityTimeout: 85
    readonly property real flickTime: 0.12
    readonly property real panelStretch: 0.055
    readonly property real cardStretch: 0.08
    readonly property real controlStretch: 0.13
    readonly property real pressStretch: 0.035
    readonly property real panelStretchSpeed: 1750
    readonly property real controlStretchSpeed: 500
    readonly property real deformationResponse: 0.17
    readonly property real deformationDamping: 0.86

    function stretchFactor(speed, fullSpeed, amount) {
        return 1 + amount * reveal(Math.abs(speed), 0, fullSpeed);
    }

    function axisStretch(vx, vy, fullSpeed, amount) {
        const speed = Math.hypot(vx, vy);
        if (speed === 0)
            return 1;
        return Math.pow(stretchFactor(speed, fullSpeed, amount), (vx * vx - vy * vy) / (speed * speed));
    }

    function tweenSpeed(progress, distance, duration) {
        const t = Math.max(0, Math.min(1, progress));
        return 6 * t * (1 - t) * distance * 1000 / duration;
    }

    function cornerPosition(x, y, width, height, scale, rotation) {
        const angle = rotation * Math.PI / 180;
        const c = Math.cos(angle);
        const s = Math.sin(angle);
        return Qt.point(x + (width + scale * (c * width - s * height)) / 2,
            y + (height + scale * (s * width + c * height)) / 2);
    }

    function rubberBand(distance, span) {
        const scaled = distance * 0.55;
        return span * scaled / (span + Math.abs(scaled));
    }

    function reveal(progress, start, end) {
        const t = Math.max(0, Math.min(1, (progress - start) / (end - start)));
        return t * t * (3 - 2 * t);
    }

    readonly property int easeOut: Easing.OutCubic
    readonly property int easeIn: Easing.InCubic
    readonly property int easeInOut: Easing.InOutCubic
    readonly property var quickOut: [0.18, 0.82, 0.28, 1, 1, 1]
    readonly property var quickIn: [0.45, 0, 0.82, 0.36, 1, 1]
}
