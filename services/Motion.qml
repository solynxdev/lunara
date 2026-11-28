pragma Singleton
import Quickshell
import ".."
import QtQuick

// One place for every duration and easing curve. Components never hard-code a
// magic number: they read Motion.* so the whole shell can be retuned at once.
Singleton {
    readonly property int instant: 80
    readonly property int fast: duration(120)

    function duration(milliseconds) {
        return Config.reduceMotion ? Math.min(90, milliseconds) : milliseconds;
    }
    readonly property int normal: duration(180)
    readonly property int slow: duration(240)
    readonly property int slower: 360
    readonly property int overlay: duration(220)

    // Island-specific perceptual timings.
    readonly property int press: duration(65)
    readonly property int release: duration(175)
    readonly property real pressedScale: 0.975
    readonly property int hoverIntent: 110
    readonly property int hoverGrace: 160
    readonly property int islandMorph: 400
    readonly property int edgeDeparture: duration(145)
    readonly property int edgeArrival: duration(265)
    readonly property int wallpaper: 900
    readonly property int wallpaperReveal: 4000
    readonly property int dashboardOpen: duration(520)
    readonly property int dashboardClose: duration(280)
    readonly property int notificationIn: duration(280)
    readonly property int notificationOut: duration(185)
    readonly property int contentOut: duration(125)
    readonly property int contentIn: duration(165)
    readonly property int stagger: 10
    readonly property int osd: 1600

    // Lock. The surface is already up when the compositor maps it, so the intro
    // is a per-element settle (avatar, clock, date, field, media, power) rather
    // than one group fade. Unlock holds the surface while the content leaves.
    readonly property int lockStagger: 34
    readonly property int lockClockIn: duration(300)
    readonly property int lockExit: duration(240)
    readonly property int lockResultHold: 120
    readonly property int lockUnlock: lockResultHold + lockExit + 40
    readonly property int lockFocus: duration(180)
    readonly property int lockMessage: duration(150)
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
    readonly property real panelStretch: Config.reduceMotion ? 0 : 0.055
    readonly property real cardStretch: Config.reduceMotion ? 0 : 0.08
    readonly property real controlStretch: Config.reduceMotion ? 0 : 0.13
    readonly property real pressStretch: Config.reduceMotion ? 0 : 0.035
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

    function carouselDistance(distance, falloff, reduction) {
        const magnitude = Math.abs(distance);
        const fraction = Math.min(1, magnitude / falloff);
        const compressed = falloff * Math.pow(fraction, 3) * (1 - fraction / 2)
            + Math.max(0, magnitude - falloff);
        return Math.sign(distance) * (magnitude - reduction * compressed);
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
