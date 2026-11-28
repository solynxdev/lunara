import "../.."
import "../../vendor/serpantinum/reusables/display" as Effects
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

Controls.Button {
    id: button
    property color accentColor: "transparent"
    property color onAccentColor: Theme.m3Surface
    readonly property bool accented: accentColor.a > 0
    property real accentAmount: accented ? (checked ? 1 : hovered ? 0.16 : 0.09) : 0
    Behavior on accentAmount {
        NumberAnimation { duration: Config.reduceMotion ? 0 : Motion.fast; easing.type: Motion.easeOut }
    }
    property bool primary: false
    property bool alignLeft: false
    property bool quiet: false
    property bool tonal: false
    property bool destructive: false
    property int holdDuration: 0
    readonly property real holdProgress: holdMotion.progress
    signal held()
    property string glyph: ""
    readonly property bool filled: primary || destructive || checked
    readonly property color foreground: destructive ? Theme.m3OnErrorContainer
        : accented ? (accentAmount >= 0.65 ? onAccentColor : accentColor) : primary ? Theme.m3OnPrimary : checked ? Theme.m3OnSecondaryContainer : Theme.m3OnSurface
    property real pressDepth: holdConfirm.running ? -0.7 : down ? 1 : 0
    readonly property real pressScale: 1 + (Motion.pressedScale - 1) * pressDepth
    readonly property real spread: Motion.stretchFactor(pressDepth, 1, Motion.pressStretch)

    leftPadding: text === "" ? 0 : Theme.spaceMedium
    rightPadding: leftPadding
    implicitWidth: Math.max(implicitHeight, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Theme.controlHeight
    opacity: enabled ? 1 : 0.65
    HoverHandler { cursorShape: button.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }

    QtObject {
        id: holdMotion
        property real progress: 0
        property bool armed: false
    }

    onPressed: {
        if (holdDuration > 0 && !holdConfirm.running) {
            holdDrain.stop();
            holdMotion.progress = 0;
            holdMotion.armed = true;
            holdFill.restart();
        }
    }
    onReleased: clearHold()
    onCanceled: cancelHold()
    onEnabledChanged: if (!enabled) cancelHold()
    onVisibleChanged: if (!visible) cancelHold()

    function cancelHold() {
        holdConfirm.stop();
        clearHold();
    }

    function clearHold() {
        if (holdDuration <= 0 || holdConfirm.running)
            return;
        holdMotion.armed = false;
        holdFill.stop();
        holdDrain.restart();
    }

    NumberAnimation {
        id: holdFill
        target: holdMotion
        property: "progress"
        to: 1
        duration: button.holdDuration
        onFinished: {
            if (holdMotion.armed && button.down) {
                holdMotion.armed = false;
                holdConfirm.start();
            }
        }
    }

    Timer {
        id: holdConfirm
        interval: Motion.instant
        onTriggered: {
            holdDrain.restart();
            if (button.enabled && button.visible)
                button.held();
        }
    }

    NumberAnimation {
        id: holdDrain
        target: holdMotion
        property: "progress"
        to: 0
        duration: Motion.release
        easing.type: Motion.easeOut
    }
    Behavior on pressDepth {
        NumberAnimation {
            duration: button.down ? Motion.press : Motion.release
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.quickOut
        }
    }

    background: Rectangle {
        id: plate
        radius: button.tonal && button.down ? Math.min(Theme.radiusSm, height / 2) : height / 2
        color: button.destructive ? Theme.m3ErrorContainer
            : button.accented ? Qt.tint(Theme.m3SurfaceLow, Qt.alpha(button.accentColor, button.accentAmount))
            : button.primary ? Theme.m3Primary : button.checked ? Theme.m3SecondaryContainer
            : button.tonal ? Qt.alpha(Theme.m3SurfaceHigh, 0.68)
            : button.hovered ? Theme.glassPanelHover : button.quiet ? "transparent" : Theme.glassShell
        Behavior on radius { NumberAnimation { duration: Motion.normal; easing.type: Motion.easeOut } }
        border.width: button.visualFocus ? 2 : 0
        border.color: button.filled || button.accented ? button.foreground : Theme.m3Primary
        transform: Scale {
            origin.x: plate.width / 2
            origin.y: plate.height / 2
            xScale: button.pressScale * button.spread
            yScale: button.pressScale / button.spread
        }
        Behavior on color {
            enabled: !button.accented
            ColorAnimation { duration: Motion.fast }
        }

        Rectangle {
            anchors.fill: parent
            visible: button.tonal
            radius: parent.radius
            color: button.foreground
            opacity: button.down || button.visualFocus ? 0.12 : button.hovered ? 0.08 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
        }

        Loader {
            anchors.fill: parent
            active: button.holdDuration > 0 && button.holdProgress > 0
            sourceComponent: GraphicsInfo.api === GraphicsInfo.Software ? solidFill : liquidFill
        }

        Component {
            id: solidFill
            Item {
                Rectangle {
                    width: parent.width * button.holdProgress
                    height: parent.height
                    radius: plate.radius
                    color: Qt.alpha(Theme.m3Primary, holdConfirm.running ? 0.48 : 0.25)
                }
            }
        }

        Component {
            id: liquidFill
            Effects.FluidWave {
                id: liquid
                radius: plate.radius
                vertical: 0
                fillLevel: button.holdProgress
                waveAmp: 22 * Math.sin(fillLevel * Math.PI)
                color1: Qt.alpha(Theme.m3Primary, holdConfirm.running ? 0.48 : 0.22)
                color2: Qt.alpha(Theme.m3Primary, holdConfirm.running ? 0.48 : 0.35)
                FrameAnimation {
                    running: liquid.fillLevel > 0 && liquid.fillLevel < 1
                    onTriggered: liquid.phase = (liquid.phase + frameTime * 8) % (2 * Math.PI)
                }
            }
        }
    }

    contentItem: Item {
        implicitWidth: content.implicitWidth
        implicitHeight: content.implicitHeight

        RowLayout {
            id: content
            width: Math.min(implicitWidth, parent.width)
            anchors.verticalCenter: parent.verticalCenter
            x: button.alignLeft ? 0 : (parent.width - width) / 2
            spacing: Theme.gap
            transform: Scale {
                origin.x: content.width / 2
                origin.y: content.height / 2
                xScale: button.pressScale * button.spread
                yScale: button.pressScale / button.spread
            }

            Text {
                visible: button.glyph !== ""
                text: holdConfirm.running ? "\uf00c" : button.glyph
                color: button.foreground
                font.family: Theme.iconFont
                font.pixelSize: Theme.labelSize
            }

            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                visible: button.text !== ""
                text: button.text
                color: button.foreground
                font.family: Theme.font
                font.pixelSize: button.font.pixelSize
                font.weight: Theme.weightSemibold
                elide: Text.ElideRight
            }
        }
    }

    font.pixelSize: Theme.bodySize
}
