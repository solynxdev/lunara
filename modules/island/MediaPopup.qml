import "../.."
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

Item {
    id: root

    required property var player
    property bool expanded: false
    property bool embedded: false
    property bool bottomEdge: false
    property var players: []
    readonly property bool multiplePlayers: players.length > 1
    signal toggleExpanded()
    signal playerSelected(var player)

    readonly property bool activePlayer: !!player
    readonly property bool playing: activePlayer && player.isPlaying
    readonly property real duration: activePlayer && player.lengthSupported ? Math.max(0, player.length) : 0
    readonly property bool hasPosition: activePlayer && player.positionSupported && duration > 0
    readonly property bool seekable: hasPosition && player.canSeek
    readonly property string trackKey: activePlayer ? String(player.trackTitle) + "\n" + String(player.trackArtist) : ""
    onTrackKeyChanged: positionTick++
    readonly property real progress: {
        const update = positionTick;
        return hasPosition ? Util.clamp(player.position / duration, 0, 1) : 0;
    }
    property real expandProgress: expanded ? 1 : 0
    readonly property real inset: embedded ? 0 : Theme.spaceXSmall + (Theme.spaceMedium - Theme.spaceXSmall) * expandProgress
    readonly property real compactArtSize: Math.max(22, Theme.barHeight - 2 * Theme.spaceXSmall)
    readonly property real artSize: embedded
        ? Math.max(32, Math.min(72, height - Theme.controlHeight - Theme.gap, width * 0.23))
        : compactArtSize + (72 - compactArtSize) * expandProgress
    readonly property real actionSize: expanded ? Theme.controlHeight : Math.max(22, Theme.barHeight - Theme.gap)
    readonly property string identity: activePlayer ? (player.identity || "Media player") : ""
    property int positionTick: 0

    clip: true
    Behavior on expandProgress {
        NumberAnimation {
            duration: Motion.overlay
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.quickOut
        }
    }

    Timer {
        interval: 500
        repeat: true
        running: root.enabled && root.hasPosition && root.playing
        onTriggered: root.positionTick++
    }

    RowLayout {
        id: trackRow
        anchors {
            left: parent.left
            right: parent.right
            leftMargin: root.embedded ? 0 : root.inset + Theme.spaceXSmall
            rightMargin: root.inset
        }
        y: root.embedded ? Math.max(0, (parent.height - height - footer.height - Theme.gap) / 2)
            : Math.max(0, (parent.height - height) / 2) * (1 - root.expandProgress)
                + root.inset * root.expandProgress
        spacing: Theme.gap

        Squircle {
            id: cover
            Layout.preferredWidth: root.artSize
            Layout.preferredHeight: root.artSize
            radius: root.expanded ? Theme.radiusCard : Theme.radiusSm
            color: Theme.m3SecondaryContainer
            clipContent: true
            transform: TrackedStretch {
                subject: cover
                samplePosition: Qt.point(cover.x, trackRow.y)
            }

            Text {
                anchors.centerIn: parent
                text: "\uf001"
                visible: coverImage.status !== Image.Ready
                font.family: Theme.iconFont
                font.pixelSize: root.expanded ? Theme.titleSize : Theme.labelSize
                color: Theme.m3OnSecondaryContainer
            }

            Image {
                id: coverImage
                anchors.fill: parent
                source: root.activePlayer ? root.player.trackArtUrl || "" : ""
                visible: status === Image.Ready
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(144, 144)
                asynchronous: true
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: root.expanded ? Theme.spaceXSmall : 0

            Text {
                Layout.fillWidth: true
                text: root.activePlayer ? (root.player.trackTitle || root.identity) : ""
                font.family: Theme.font
                font.pixelSize: root.expanded ? Theme.titleSize : Theme.labelSize
                font.weight: Theme.weightSemibold
                color: Theme.m3OnSurface
                wrapMode: root.expanded ? Text.WordWrap : Text.NoWrap
                maximumLineCount: root.expanded ? 2 : 1
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: root.expanded || Theme.barHeight >= 34
                text: root.activePlayer ? (root.player.trackArtist || root.player.trackAlbum || root.identity) : ""
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
                color: Theme.m3OnSurfaceVariant
                elide: Text.ElideRight
            }
        }

        RowLayout {
            spacing: Theme.spaceXSmall

            MediaButton {
                glyph: "\uf048"
                label: "Previous track"
                enabled: root.activePlayer && root.player.canGoPrevious
                onClicked: root.player.previous()
            }
            MediaButton {
                glyph: root.playing ? "\uf04c" : "\uf04b"
                label: root.playing ? "Pause" : "Play"
                primary: true
                enabled: root.activePlayer && (root.playing ? root.player.canPause : root.player.canPlay)
                onClicked: root.player.togglePlaying()
            }
            MediaButton {
                glyph: "\uf051"
                label: "Next track"
                enabled: root.activePlayer && root.player.canGoNext
                onClicked: root.player.next()
            }
            MediaButton {
                visible: !root.embedded
                glyph: root.expanded ? "\uf00d" : (root.bottomEdge ? "\uf077" : "\uf078")
                label: root.expanded ? "Close media popup" : "Expand media controls"
                onClicked: root.toggleExpanded()
            }
        }
    }

    RowLayout {
        id: footer
        visible: opacity > 0
        enabled: root.expanded
        opacity: root.expandProgress * Motion.reveal(root.height - trackRow.height - 2 * root.inset,
            Theme.gap, height)
        anchors {
            left: parent.left
            right: parent.right
            bottom: root.embedded ? undefined : parent.bottom
            margins: root.embedded ? 0 : Theme.spaceMedium
        }
        y: root.embedded ? trackRow.y + trackRow.height + Theme.gap : 0
        height: Theme.controlHeight
        spacing: Theme.gap

        Controls.ComboBox {
            id: sourcePicker
            visible: root.multiplePlayers
            Layout.preferredWidth: 128
            Layout.maximumWidth: 128
            model: root.players.map(player => player.identity || player.dbusName || "Media player")
            currentIndex: root.players.indexOf(root.player)
            font.family: Theme.font
            font.pixelSize: Theme.labelSize
            font.weight: Theme.weightMedium
            hoverEnabled: true
            leftPadding: Theme.spaceSmall
            rightPadding: Theme.controlHeight / 2 + Theme.gap
            Accessible.name: "Media player"
            onActivated: (index) => root.playerSelected(root.players[index])

            contentItem: Text {
                text: sourcePicker.displayText
                color: Theme.m3OnSecondaryContainer
                font: sourcePicker.font
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }

            indicator: Text {
                anchors.right: parent.right
                anchors.rightMargin: Theme.spaceSmall
                anchors.verticalCenter: parent.verticalCenter
                text: "\uf078"
                font.family: Theme.iconFont
                font.pixelSize: Theme.captionSize
                color: Theme.m3OnSecondaryContainer
                rotation: sourcePicker.popup.visible ? 180 : 0
                Behavior on rotation { NumberAnimation { duration: Motion.fast } }
            }

            background: Rectangle {
                radius: height / 2
                color: sourcePicker.down || sourcePicker.hovered ? Theme.m3SecondaryContainer : Theme.m3SurfaceHigh
                border.width: sourcePicker.visualFocus ? 1 : 0
                border.color: Theme.m3Primary
                Behavior on color { ColorAnimation { duration: Motion.fast } }
            }

            delegate: Controls.ItemDelegate {
                id: option
                required property int index
                required property string modelData
                readonly property bool selected: index === sourcePicker.currentIndex
                width: ListView.view?.width ?? sourcePicker.width
                height: Theme.controlHeight - Theme.spaceXSmall
                highlighted: sourcePicker.highlightedIndex === index
                hoverEnabled: true

                contentItem: RowLayout {
                    spacing: Theme.gap
                    Text {
                        Layout.fillWidth: true
                        text: option.modelData
                        color: option.selected || option.highlighted ? Theme.m3OnSecondaryContainer : Theme.m3OnSurface
                        font: sourcePicker.font
                        elide: Text.ElideRight
                    }
                    Text {
                        visible: option.selected
                        text: "\uf00c"
                        color: Theme.m3OnSecondaryContainer
                        font.family: Theme.iconFont
                        font.pixelSize: Theme.captionSize
                    }
                }

                background: Rectangle {
                    radius: Theme.radiusSm
                    color: option.selected || option.highlighted || option.hovered ? Theme.m3SecondaryContainer : "transparent"
                }
            }

            popup: Controls.Popup {
                y: -height - Theme.spaceXSmall
                width: Math.max(sourcePicker.width, 176)
                height: Math.min(contentItem.implicitHeight, root.embedded ? 192 : 92) + 2 * padding
                padding: Theme.spaceXSmall
                popupType: Controls.Popup.Item

                enter: Transition {
                    NumberAnimation { property: "opacity"; from: 0.65; to: 1; duration: Motion.fast }
                }

                contentItem: ListView {
                    clip: true
                    implicitHeight: contentHeight
                    model: sourcePicker.delegateModel
                    currentIndex: sourcePicker.highlightedIndex
                    boundsBehavior: Flickable.StopAtBounds
                    Controls.ScrollBar.vertical: EdgeScrollbar {}
                }

                background: Rectangle {
                    radius: Theme.radiusMenu
                    color: Theme.m3SurfaceHigh
                    border.width: 1
                    border.color: Theme.m3OutlineVariant
                }
            }
        }

        Text {
            visible: !root.multiplePlayers
            text: root.identity
            Layout.maximumWidth: 106
            elide: Text.ElideRight
            font.family: Theme.font
            font.pixelSize: Theme.captionSize
            color: Theme.m3OnSurfaceVariant
        }

        Item { Layout.fillWidth: true; visible: !root.hasPosition }

        ValueSlider {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            visible: root.hasPosition
            enabled: root.seekable
            alwaysShowValue: !root.seekable
            animatedProgress: true
            wavePlaying: root.playing && !Config.reduceMotion
            Accessible.name: "Playback position"
            to: root.duration
            value: root.progress * root.duration
            step: 0
            keyboardStep: 5
            formatValue: (seconds) => Util.timeText(seconds)
            onMoved: (seconds) => root.player.position = seconds
        }

        Text {
            visible: root.hasPosition
            text: Util.timeText(root.duration)
            color: Theme.m3OnSurfaceVariant
            font.family: Theme.monoFont
            font.pixelSize: Theme.captionSize
        }
    }

    component MediaButton: CanvasButton {
        id: button

        required property string label
        Accessible.name: label
        implicitHeight: root.actionSize
        quiet: true

        Controls.ToolTip {
            parent: button
            visible: button.hovered && !button.down && button.enabled
            delay: Motion.islandMorph
            text: button.label
            y: root.bottomEdge ? -height - Theme.spaceXSmall : button.height + Theme.spaceXSmall
            padding: Theme.gap

            contentItem: Text {
                text: button.label
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
                color: Theme.m3OnSurface
            }
            background: Rectangle {
                radius: Theme.radiusSm
                color: Theme.glassShell
                border.width: 1
                border.color: Theme.glassBorder
            }
        }
    }
}
