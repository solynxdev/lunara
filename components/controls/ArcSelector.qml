import "../.."
import QtQuick

Item {
    id: root

    property int count: 0
    property int numbersPerGroup: 10
    property int currentIndex: 0
    property int releaseIndex: -1
    property bool numbered: false
    property real trackingCenter: restingCenter
    property bool tracking: false
    property int visibleEachSide: 5
    property var occupied: (index) => false
    property string labelPrefix: ""
    property var thumbnail: null
    property bool thumbnailsReady: true
    property var itemLabel: null
    signal selected(int index)

    readonly property real availableStep: width / (2 * trackDistance(visibleEachSide) + 1)
    readonly property real chipGap: Math.min(Theme.spaceXSmall, availableStep / 4)
    readonly property real step: numbered ? Math.min(availableStep, markerHeight + chipGap) : availableStep
    readonly property real chipDiameter: Math.max(1, step - chipGap)
    readonly property real depthFalloff: 3.5
    readonly property real depthReduction: 0.20
    property real markerHeight: thumbnail ? Math.min(68, step * 0.76) : Theme.spaceXLarge
    readonly property real curvature: 1 - Math.cos(visibleEachSide * 0.16)
    property real bend: Math.max(0, Math.min(width * 0.14, height - markerHeight - Theme.gap))
    readonly property real center: reel.position.x
    readonly property int highlightedIndex: releaseIndex >= 0 ? releaseIndex : currentIndex
    readonly property real restingCenter: currentIndex
    readonly property int windowCount: Math.min(count, 2 * visibleEachSide + 5)
    readonly property int windowStart: Math.max(0,
        Math.min(count - windowCount, Math.floor(center) - visibleEachSide - 2))

    MotionSpring {
        id: deformation
        target: Qt.vector4d(Math.log(Motion.stretchFactor(reel.velocity.x * root.step,
            Motion.controlStretchSpeed, Motion.controlStretch)), 0, 0, 0)
        response: Motion.deformationResponse
        dampingRatio: Motion.deformationDamping
        tolerance: 0.0002
    }

    onCountChanged: snapTimer.restart()

    Timer {
        id: snapTimer
        interval: 0
        onTriggered: reel.snap()
    }

    function trackDistance(distance) {
        const magnitude = Math.abs(distance);
        const fraction = Math.min(1, magnitude / depthFalloff);
        // Integral of the same smoothstep used by marker scale.
        const compressed = depthFalloff * Math.pow(fraction, 3) * (1 - fraction / 2)
            + Math.max(0, magnitude - depthFalloff);
        return Math.sign(distance) * (magnitude - depthReduction * compressed);
    }

    function carryVelocity(slotsPerSecond) {
        reel.carryVelocity(Qt.vector4d(slotsPerSecond, 0, 0, 0));
    }

    function startAt(index) {
        reel.snap();
        if (index >= 0 && index !== restingCenter) {
            reel.position = Qt.vector4d(index, 0, 0, 0);
            reel.updateTarget();
        }
    }

    MotionSpring {
        id: reel
        target: Qt.vector4d(tracking ? root.trackingCenter : root.restingCenter, 0, 0, 0)
        tracking: root.tracking
        response: Motion.gestureResponse
        tolerance: 0.008
    }

    Repeater {
        model: root.numbered && root.count > 0 ? 2 * root.visibleEachSide : 0
        delegate: Rectangle {
            required property int index
            readonly property int slot: index < root.visibleEachSide ? index - root.visibleEachSide
                : root.count + index - root.visibleEachSide
            readonly property real distance: slot - root.center
            width: root.chipDiameter * 0.40
            height: width
            radius: width / 2
            x: (root.width - width) / 2 + root.trackDistance(distance) * root.step
            y: (root.height - height) / 2
                + (1 - Math.cos(distance * 0.16)) * root.bend / root.curvature
            color: Theme.m3OutlineVariant
            opacity: 0.42 * Util.clamp(root.visibleEachSide + 0.6 - Math.abs(distance), 0, 1)
            visible: opacity > 0
        }
    }

    Repeater {
        model: root.windowCount

        delegate: Item {
            id: marker

            required property int index
            readonly property int windowSize: Math.max(1, root.windowCount)
            readonly property int modelIndex: root.windowStart
                + (index - root.windowStart % windowSize + windowSize) % windowSize
            readonly property int slot: modelIndex % root.numbersPerGroup + 1
            readonly property real distance: modelIndex - root.center
            readonly property real angle: distance * 0.16
            readonly property bool active: modelIndex === root.highlightedIndex
            readonly property real depthScale: 1 - root.depthReduction * Motion.reveal(Math.abs(distance), 0, root.depthFalloff)

            width: root.step
            height: root.markerHeight
            x: (root.width - width) / 2 + root.trackDistance(distance) * root.step
            y: (root.numbered ? (root.height - height) / 2 : 0)
                + (root.numbered && active ? 0 : (1 - Math.cos(angle)) * root.bend / root.curvature)
            opacity: Math.max(0, Math.min(1, root.visibleEachSide + 0.95 - Math.abs(distance)))
            visible: opacity > 0
            z: active ? 2 : 1

            Accessible.role: Accessible.Button
            Accessible.name: root.itemLabel ? root.itemLabel(modelIndex)
                : root.labelPrefix + (root.numbered ? slot : modelIndex + 1)
            Accessible.selected: active
            Accessible.onPressAction: root.selected(modelIndex)

            Item {
                anchors.fill: parent
                scale: marker.active ? 1 : marker.depthScale
                transform: MotionStretch {
                    origin: Qt.point(marker.width / 2, marker.height / 2)
                    velocity: Qt.point(marker.depthScale,
                        Math.sin(marker.angle) * root.bend * 0.16 / Math.max(1, root.step * root.curvature))
                    along: Math.exp(deformation.position.x)
                }

                Loader {
                    id: thumbnailLoader
                    anchors.centerIn: parent
                    active: root.thumbnailsReady && !!root.thumbnail && marker.visible
                    width: marker.width - Theme.gap
                    height: marker.height
                    anchors.verticalCenterOffset: hit.hovered ? -Theme.spaceXSmall : 0
                    Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: Motion.release; easing.type: Motion.easeOut } }
                    scale: pointer.pressed ? Motion.pressedScale
                        : marker.active ? 1.10 : hit.hovered ? 1.03 : 0.91
                    Behavior on scale {
                        NumberAnimation { duration: pointer.pressed ? Motion.press : Motion.release; easing.type: Motion.easeOut }
                    }

                    sourceComponent: Squircle {
                        radius: Theme.radiusSm
                        color: Theme.glassInset
                        clipContent: true

                        Image {
                            anchors.fill: parent
                            source: root.thumbnail(marker.modelIndex)
                            sourceSize: Qt.size(192, 128)
                            asynchronous: true
                            fillMode: Image.PreserveAspectCrop
                            opacity: marker.active || hit.hovered ? 1 : 0.81
                        }
                    }
                }

                Squircle {
                    anchors.centerIn: thumbnailLoader
                    width: thumbnailLoader.width * thumbnailLoader.scale
                    height: thumbnailLoader.height * thumbnailLoader.scale
                    visible: thumbnailLoader.active && marker.active
                    radius: Theme.radiusSm
                    borderWidth: 2
                    borderColor: Theme.m3Primary
                }

                Rectangle {
                    anchors.centerIn: parent
                    visible: !root.thumbnail
                    width: root.numbered
                        ? root.chipDiameter
                        : (marker.active ? Theme.spaceLarge : Theme.gap)
                    height: root.numbered ? width : Theme.gap
                    radius: height / 2
                    color: marker.active ? Theme.m3Primary
                        : hit.hovered ? Theme.m3SecondaryContainer
                        : !root.numbered ? Theme.m3Outline
                        : root.occupied(marker.modelIndex) ? Theme.m3SurfaceHighest : Theme.m3SurfaceHigh
                    Behavior on width {
                        enabled: !root.numbered
                        NumberAnimation { duration: Motion.fast; easing.type: Motion.easeOut }
                    }
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: root.numbered
                scale: marker.active ? 1 : marker.depthScale
                text: marker.slot
                font.family: Theme.font
                font.pixelSize: Math.min(root.chipDiameter * 0.74, marker.active ? Theme.bodySize : Theme.captionSize)
                font.weight: Theme.weightSemibold
                color: marker.active ? Theme.m3OnPrimary
                    : hit.hovered ? Theme.m3OnSecondaryContainer : Theme.m3OnSurface
            }

            Item {
                anchors.centerIn: parent
                width: marker.width * marker.depthScale
                height: marker.height
                HoverHandler { id: hit; cursorShape: Qt.PointingHandCursor }
                TapHandler { id: pointer; onTapped: root.selected(marker.modelIndex) }
            }
        }
    }
}
