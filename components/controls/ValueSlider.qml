import QtQuick
import "../.."

Item {
    id: root

    property real value: 0
    property real from: 0
    property real to: 100
    property real step: 1
    property real keyboardStep: step > 0 ? step : (to - from) / 100
    property int decimals: 0
    property string suffix: ""
    property var formatValue: (amount) => amount.toFixed(root.decimals) + root.suffix
    property bool live: true
    property bool alwaysShowValue: false
    property bool animatedProgress: false
    property bool wavePlaying: false
    property color trackColor: Theme.m3SurfaceHighest
    property color fillColor: Theme.m3Primary
    property color handleColor: fillColor
    signal moved(real value)
    signal gestureStarted()
    signal gestureFinished(bool canceled)

    property real preview: 0
    property bool mouseFocus: false
    readonly property real displayValue: pointer.pressed ? preview : value
    readonly property string valueText: formatValue(displayValue)
    readonly property bool showValue: alwaysShowValue || pointer.containsMouse || pointer.pressed
        || (activeFocus && !mouseFocus)
    readonly property real trackInset: Math.min(width / 3,
        Math.ceil(Math.max(minText.advanceWidth, maxText.advanceWidth) / 2) + Theme.spaceXSmall)

    implicitWidth: 190
    implicitHeight: Theme.controlHeight
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Slider
    Accessible.name: parent?.controlLabel ?? ""
    Accessible.description: valueText
    onActiveFocusChanged: if (!activeFocus) mouseFocus = false

    Keys.onLeftPressed: root.adjust(-1)
    Keys.onRightPressed: root.adjust(1)
    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Home || event.key === Qt.Key_End) {
            root.mouseFocus = false;
            root.moved(event.key === Qt.Key_Home ? root.from : root.to);
            event.accepted = true;
        }
    }

    function adjust(direction) {
        mouseFocus = false;
        moved(quantize(value + keyboardStep * direction));
    }

    readonly property real ratio: to > from ? Util.clamp((displayValue - from) / (to - from), 0, 1) : 0
    property real shownRatio: ratio
    Behavior on shownRatio {
        enabled: root.animatedProgress && !pointer.pressed
        NumberAnimation { duration: Motion.normal; easing.type: Motion.easeOut }
    }
    readonly property bool useWave: animatedProgress && GraphicsInfo.api !== GraphicsInfo.Software

    function quantize(raw) {
        const clamped = Util.clamp(raw, from, to);
        if (step <= 0 || clamped === from || clamped === to)
            return clamped;
        return Math.min(to, Math.round((clamped - from) / step) * step + from);
    }

    function valueAt(x) {
        return quantize(from + Util.clamp((x - track.x) / Math.max(1, track.width), 0, 1) * (to - from));
    }

    TextMetrics {
        id: minText
        font: valueLabel.font
        text: root.formatValue(root.from)
    }

    TextMetrics {
        id: maxText
        font: valueLabel.font
        text: root.formatValue(root.to)
    }

    Rectangle {
        id: track
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: root.trackInset
            rightMargin: root.trackInset
        }
        height: Theme.spaceXSmall
        radius: height / 2
        color: root.trackColor

        Rectangle {
            visible: !root.useWave
            width: track.width * root.shownRatio
            height: parent.height
            radius: parent.radius
            color: root.enabled ? root.fillColor : Theme.m3OnSurfaceVariant
        }
    }

    Loader {
        anchors.fill: parent
        active: root.useWave && root.visible
        sourceComponent: ShaderEffect {
            id: wave
            property color waveColor: root.fillColor
            property vector2d itemSize: Qt.vector2d(width, height)
            property real pad: root.trackInset
            property real cy: height / 2
            property real endX: pad + track.width * root.shownRatio
            property real strokeWidth: Theme.spaceXSmall
            property real amplitude: 6
            property real trackAlpha: 0
            property real startTaper: 22
            property real phase: 0
            property vector4d shape0: Qt.vector4d(0.65, 0.5, 24, 42)
            property vector4d shape1: Qt.vector4d(0.5, 0.9, 20, 28)
            property vector4d motion0: Qt.vector4d(1, 0, 0, 0)
            property vector4d motion1: Qt.vector4d(2, 1, Math.PI, 0)
            fragmentShader: Qt.resolvedUrl("../../assets/shaders/audio/seekbar_wave.frag.qsb")

            FrameAnimation {
                running: root.wavePlaying && root.shownRatio > 0
                onTriggered: wave.phase = (wave.phase + frameTime * 4 * Math.PI / 3.4) % (4 * Math.PI)
            }
        }
    }

    Rectangle {
        id: thumb
        anchors.verticalCenter: parent.verticalCenter
        x: Util.clamp(track.x + track.width * root.shownRatio - width / 2, 0, root.width - width)
        width: Math.min(root.width, root.showValue ? Math.max(height, valueLabel.implicitWidth + 2 * Theme.spaceXSmall) : height)
        height: Math.min(root.height, root.showValue ? Theme.spaceLarge : Theme.spaceSmall)
        radius: height / 2
        color: root.enabled ? root.handleColor : Theme.m3SurfaceHighest
        border.width: root.activeFocus ? 1 : 0
        border.color: Theme.m3OnSurface
        clip: true
        transform: TrackedStretch {
            subject: thumb
            samplePosition: Qt.point(track.width * root.shownRatio, 0)
            origin: Qt.point(thumb.width * (1 - root.shownRatio), thumb.height / 2)
        }

        Behavior on width { NumberAnimation { duration: Motion.release; easing.type: Motion.easeOut } }
        Behavior on height { NumberAnimation { duration: Motion.release; easing.type: Motion.easeOut } }

        Text {
            id: valueLabel
            anchors.centerIn: parent
            text: root.valueText
            color: root.enabled ? Theme.m3OnPrimary : Theme.m3OnSurface
            font.family: Theme.font
            font.pixelSize: Theme.captionSize
            font.weight: Theme.weightSemibold
            opacity: root.showValue ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.press; easing.type: Motion.easeOut } }
        }
    }

    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.SizeHorCursor
        onPressed: (mouse) => {
            root.gestureStarted();
            root.mouseFocus = true;
            root.forceActiveFocus(Qt.MouseFocusReason);
            root.preview = root.valueAt(mouse.x);
            if (root.live)
                root.moved(root.preview);
        }
        onPositionChanged: (mouse) => {
            if (pressed) {
                root.preview = root.valueAt(mouse.x);
                if (root.live)
                    root.moved(root.preview);
            }
        }
        onReleased: (mouse) => {
            const finalValue = root.valueAt(mouse.x);
            if (!root.live || finalValue !== root.preview)
                root.moved(finalValue);
            root.gestureFinished(false);
        }
        onCanceled: root.gestureFinished(true)
    }
}
