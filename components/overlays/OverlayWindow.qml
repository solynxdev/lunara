import Quickshell
import "../.."
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick

// Shared overlay shell: full-screen scrim, centered or top-aligned card, focus,
// Escape, and an open/close animation that keeps the window mapped until the
// reverse animation finishes. Subclass it and put content directly inside.
PanelWindow {
    id: root

    property bool open: false
    property bool inputSuspended: false
    property bool modalKeyboard: true
    readonly property bool acceptsInput: open && !fullscreen && !inputSuspended
    property string screenHint: Ui.requestScreen
    property bool fullBleed: false
    property bool fadeOnOpen: true
    property bool fadeOnClose: true
    property int closingDuration: Motion.fast
    property var closingCurve: Motion.quickIn
    property color fullBleedColor: Theme.base
    readonly property Item inputSurface: scrimInput
    property var dismiss: () => Ui.closeAll()
    property bool topAligned: false
    property real topMargin: 80
    property bool bottomAligned: false
    property real bottomMargin: 24
    property real cardWidth: 640
    property real cardHeight: 420
    property int cardRadius: Theme.radiusPanel
    property color scrimColor: Theme.overlay
    // Dashboard leaves the top strip clear so the island stays legible above it.
    property real scrimTop: 0
    property var shellLayer: WlrLayer.Top

    default property alias contentData: card.contentData

    signal didOpen()
    signal didClose()

    property var lockedScreen: null
    readonly property bool fullscreen: Ui.isFullscreenOn(
        root.lockedScreen ? String(root.lockedScreen.name) : root.screenHint)
    property string phase: "closed"
    property real progress: 0

    function pickScreen() {
        const screens = Quickshell.screens;
        const wanted = screenHint !== ""
            ? screenHint
            : (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "");
        for (let i = 0; i < screens.length; i++) {
            if (screens[i].name === wanted)
                return screens[i];
        }
        return screens.length > 0 ? screens[0] : null;
    }

    screen: lockedScreen
    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    color: "transparent"
    visible: phase !== "closed" && !root.fullscreen
    // Release keyboard and pointer focus as soon as close starts. Keep the
    // surface mapped only for its visual exit animation.
    focusable: root.acceptsInput
    exclusionMode: ExclusionMode.Ignore
    // Closed or closing overlays stay mapped only for animation; an empty
    // click mask lets pointer events pass through to desktop windows.
    mask: Region { item: root.acceptsInput ? scrimInput : null }

    WlrLayershell.layer: root.shellLayer
    WlrLayershell.namespace: "lunara-overlay"
    WlrLayershell.keyboardFocus: root.acceptsInput
        ? (root.modalKeyboard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
        : WlrKeyboardFocus.None

    onOpenChanged: {
        if (open) {
            lockedScreen = pickScreen();
            phase = "opening";
            didOpen();
            animateReveal(true);
        } else if (phase !== "closed") {
            phase = "closing";
            animateReveal(false);
        }
    }

    function animateReveal(opening) {
        reveal.stop();
        reveal.to = opening ? 1 : 0;
        reveal.duration = opening ? Motion.overlay : root.closingDuration;
        reveal.easing.bezierCurve = opening ? Motion.quickOut : root.closingCurve;
        reveal.start();
    }

    onFullscreenChanged: {
        if (root.fullscreen && root.open)
            Ui.closeAll();
    }

    Component.onCompleted: lockedScreen = pickScreen()

    NumberAnimation {
        id: reveal
        target: root
        property: "progress"
        easing.type: Easing.BezierSpline
        onFinished: {
            if (root.open) {
                root.phase = "open";
            } else {
                root.phase = "closed";
                root.didClose();
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.acceptsInput
        onActivated: root.dismiss()
    }

    Rectangle {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        y: root.scrimTop
        height: parent.height - root.scrimTop
        color: root.scrimColor
        opacity: root.progress
    }

    MouseArea {
        id: scrimInput
        anchors.fill: parent
        enabled: root.acceptsInput
        onClicked: root.dismiss()
    }

    GlassCard {
        id: card
        elevated: !root.fullBleed
        width: root.cardWidth
        height: root.cardHeight
        x: (parent.width - width) / 2
        y: root.fullBleed ? 0 : root.topAligned
            ? root.topMargin + (1 - root.progress) * 10
            : (root.bottomAligned
                ? parent.height - root.bottomMargin - height - (1 - root.progress) * 10
                : (parent.height - height) / 2 + (1 - root.progress) * 12)
        radius: root.cardRadius
        color: root.fullBleed ? root.fullBleedColor : Theme.glassShell
        clipContent: false
        opacity: (root.phase === "closing" ? root.fadeOnClose : root.fadeOnOpen) ? root.progress : 1
        scale: root.fullBleed ? 1 : 0.97 + 0.03 * root.progress
        transform: TrackedStretch {
            subject: card
            amount: root.fullBleed ? 0 : Motion.panelStretch
            fullSpeed: Motion.controlStretchSpeed / 3
        }
        enabled: root.acceptsInput

        MouseArea {
            anchors.fill: parent
        }
    }
}
