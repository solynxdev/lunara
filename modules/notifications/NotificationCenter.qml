import Quickshell
import "../.."
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

// In-shell notification history, hosted inside the island. DND silences popups,
// never history, so this stays reachable from the island bell and the dashboard
// digest. The card height follows the list until it reaches its cap.
Item {
    id: root

    property string screenName: ""
    Timer { id: clearConfirmation; interval: 4000 }

    readonly property real preferredWidth: 500
    property real listHeight: 96
    readonly property real preferredHeight: 2 * Theme.spaceMedium + 2 * Theme.controlHeight + 2 * Theme.gap + root.listHeight
    readonly property string query: search.text.trim().toLocaleLowerCase()
    readonly property var entries: query === "" ? Notif.history : Notif.history.filter(entry =>
        [entry.appName, entry.summary, entry.body].some(text => text.toLocaleLowerCase().includes(query)))

    function iconPath(entry) {
        if (entry && entry.image)
            return entry.image;
        const path = entry && entry.appIcon ? Quickshell.iconPath(String(entry.appIcon), true) : "";
        return path ? String(path) : "";
    }

    function invoke(entry, identifier) {
        if (!entry)
            return;
        Notif.invoke(entry, identifier);
        Notif.read(entry);
    }

    Column {
        anchors.fill: parent
        anchors.margins: Theme.spaceMedium
        spacing: Theme.gap

        RowLayout {
            width: parent.width
            height: Theme.controlHeight
            spacing: Theme.gap

            Text {
                Layout.alignment: Qt.AlignVCenter
                text: "Notifications"
                color: Theme.m3OnSurface
                font.family: Theme.font
                font.pixelSize: Theme.titleSize
                font.weight: Theme.weightMedium
            }

            Squircle {
                Layout.alignment: Qt.AlignVCenter
                visible: Notif.unread > 0
                implicitWidth: Math.max(height, unreadText.implicitWidth + 2 * Theme.gap)
                implicitHeight: Theme.spaceLarge
                radius: height / 2
                color: Theme.m3SecondaryContainer

                Text {
                    id: unreadText
                    anchors.centerIn: parent
                    text: Notif.unread
                    color: Theme.m3OnSecondaryContainer
                    font.family: Theme.font
                    font.pixelSize: Theme.captionSize
                    font.weight: Font.Medium
                }
            }

            Item { Layout.fillWidth: true }

            CanvasButton {
                glyph: "\uf186"
                text: root.width >= 450 ? "DND" : ""
                checked: Config.dnd
                Accessible.name: "Do Not Disturb"
                Accessible.checkable: true
                Accessible.checked: Config.dnd
                onClicked: Notif.toggleDnd()
            }
            CanvasButton {
                text: clearConfirmation.running ? "Clear all?" : "Clear"
                quiet: true
                enabled: Notif.history.length > 0
                Accessible.name: "Clear notification history"
                onClicked: {
                    if (clearConfirmation.running) {
                        clearConfirmation.stop();
                        Notif.clearAll();
                    } else {
                        clearConfirmation.start();
                    }
                }
            }
            CanvasButton {
                glyph: "\uf00d"
                quiet: true
                Accessible.name: "Close notification history"
                onClicked: Ui.closeNotifications()
            }
        }

        SurfaceInput {
            id: search
            width: parent.width
            glyph: "\uf002"
            placeholderText: "Search notifications"
        }

        Item {
            width: parent.width
            height: root.listHeight
            clip: true

            ListView {
                id: list

                Controls.ScrollBar.vertical: EdgeScrollbar {}
                anchors.fill: parent
                model: root.entries
                spacing: Theme.gap
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                visible: root.entries.length > 0
                cacheBuffer: 124

                onContentHeightChanged: root.listHeight = Math.max(96,
                    Math.min(460, contentHeight))

                delegate: GlassCard {
                    id: entryCard

                    required property var modelData

                    readonly property var entry: modelData
                    readonly property bool critical: entry.urgency === NotificationUrgency.Critical
                    readonly property string icon: root.iconPath(entry)
                    readonly property var actions: entry.actions ? entry.actions.filter(action => action.identifier !== "default").slice(0, 3) : []

                    width: list.width
                    height: entryContent.implicitHeight + 2 * Theme.spaceMedium
                    color: entryHover.hovered && opensItem ? Theme.glassPanelHover : Theme.glassPanel
                    borderWidth: critical ? 1 : 0
                    borderColor: Theme.m3Error
                    readonly property bool opensItem: entry.actions.some(action => action.identifier === "default")

                    opacity: 0
                    scale: 0.985

                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    Behavior on borderColor { ColorAnimation { duration: Motion.fast } }
                    Behavior on opacity { NumberAnimation { duration: Motion.overlay; easing.type: Motion.easeOut } }
                    Behavior on scale { NumberAnimation { duration: Motion.overlay; easing.type: Motion.easeOut } }

                    Component.onCompleted: {
                        opacity = 1;
                        scale = 1;
                    }

                    HoverHandler { id: entryHover }
                    property real swipeDistance: 0
                    property bool swiping: false
                    property bool dismissing: false
                    transform: MotionStretch {
                        origin: Qt.point(entryCard.width / 2, entryCard.height / 2)
                        offset: Qt.point(swipeMotion.position.x, 0)
                        velocity: Qt.point(swipeMotion.velocity.x, 0)
                        amount: Motion.cardStretch
                    }

                    MotionSpring {
                        id: swipeMotion
                        target: Qt.vector4d(entryCard.swipeDistance, 0, 0, 0)
                        tracking: entryCard.swiping
                        response: entryCard.dismissing ? Motion.controlResponse : Motion.gestureResponse
                        tolerance: 1
                        onSettled: {
                            if (entryCard.dismissing)
                                Notif.dismiss(entryCard.entry);
                        }
                    }

                    DragHandler {
                        id: swipe
                        target: null
                        yAxis.enabled: false
                        enabled: !entryCard.dismissing
                        property real grabX: 0
                        property real speed: 0
                        property double sampledAt: 0
                        property bool canceled: false
                        onActiveTranslationChanged: {
                            if (active) {
                                entryCard.swipeDistance = grabX + activeTranslation.x;
                                speed = centroid.velocity.x;
                                sampledAt = Date.now();
                            }
                        }
                        onActiveChanged: {
                            if (active) {
                                grabX = swipeMotion.position.x;
                                entryCard.swipeDistance = grabX;
                                entryCard.swiping = true;
                                sampledAt = 0;
                                canceled = false;
                            } else {
                                entryCard.swiping = false;
                                Qt.callLater(() => {
                                    if (active)
                                        return;
                                    const velocity = !canceled && Date.now() - sampledAt < Motion.velocityTimeout ? speed : 0;
                                    const projected = entryCard.swipeDistance
                                        + Util.clamp(velocity * Motion.flickTime, -entryCard.width * 0.15, entryCard.width * 0.15);
                                    entryCard.dismissing = !canceled && Math.abs(projected) > entryCard.width * 0.27;
                                    entryCard.swipeDistance = entryCard.dismissing ? Math.sign(projected) * entryCard.width : 0;
                                    swipeMotion.carryVelocity(Util.clamp(velocity, -1800, 1800));
                                });
                            }
                        }
                        onCanceled: canceled = true
                    }

                    Column {
                        id: entryContent
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: Theme.spaceMedium
                        }
                        spacing: Theme.gap

                        RowLayout {
                            width: parent.width
                            height: Theme.spaceXLarge
                            spacing: Theme.gap

                            Squircle {
                                Layout.alignment: Qt.AlignVCenter
                                radius: Theme.radiusSm
                                color: entryCard.critical ? Theme.m3ErrorContainer : Theme.m3SecondaryContainer
                                implicitWidth: Theme.spaceXLarge
                                implicitHeight: Theme.spaceXLarge

                                Image {
                                    id: appIcon
                                    anchors.fill: parent
                                    anchors.margins: Theme.spaceXSmall
                                    sourceSize: Qt.size(Theme.spaceXLarge, Theme.spaceXLarge)
                                    source: entryCard.icon
                                    visible: source.toString() !== "" && status === Image.Ready
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !appIcon.visible
                                    text: entryCard.critical ? "\uf071" : "\uf0f3"
                                    color: entryCard.critical ? Theme.m3OnErrorContainer : Theme.m3OnSecondaryContainer
                                    font.family: Theme.iconFont
                                    font.pixelSize: Theme.labelSize
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: entryCard.entry.appName || "Notification"
                                color: Theme.m3OnSurfaceVariant
                                font.family: Theme.font
                                font.pixelSize: Theme.captionSize
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.alignment: Qt.AlignVCenter
                                visible: entryCard.critical
                                text: "Critical"
                                color: Theme.m3Error
                                font.family: Theme.font
                                font.pixelSize: Theme.captionSize
                                font.weight: Font.Medium
                            }

                            Text {
                                Layout.alignment: Qt.AlignVCenter
                                text: Qt.formatDateTime(entryCard.entry.at, "HH:mm")
                                color: Theme.m3OnSurfaceVariant
                                font.family: Theme.font
                                font.pixelSize: Theme.captionSize
                            }

                            CanvasButton {
                                implicitHeight: Theme.spaceXLarge
                                glyph: "\uf00d"
                                quiet: true
                                Accessible.name: "Dismiss notification"
                                onClicked: Notif.dismiss(entryCard.entry)
                            }
                        }

                        Text {
                            width: parent.width
                            textFormat: Text.PlainText
                            text: entryCard.entry.summary || ""
                            color: Theme.m3OnSurface
                            font.family: Theme.font
                            font.pixelSize: Theme.bodySize
                            font.weight: Theme.weightSemibold
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            visible: text !== ""
                            textFormat: Text.PlainText
                            text: entryCard.entry.body || ""
                            color: Theme.m3OnSurfaceVariant
                            font.family: Theme.font
                            font.pixelSize: Theme.labelSize
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            lineHeight: 1.05
                        }

                        Row {
                            width: parent.width
                            height: Theme.spaceXLarge
                            spacing: Theme.gap
                            visible: entryCard.actions.length > 0

                            Repeater {
                                model: entryCard.actions

                                CanvasButton {
                                    required property var modelData
                                    width: Math.min(implicitWidth, (entryContent.width - 2 * Theme.gap) / 3)
                                    implicitHeight: Theme.spaceXLarge
                                    text: modelData.text || ""
                                    font.pixelSize: Theme.labelSize
                                    onClicked: root.invoke(entryCard.entry, modelData.identifier)
                                }
                            }
                        }
                    }

                    TouchArea {
                        anchors.fill: parent
                        z: -1
                        enabled: entryCard.opensItem
                        actionName: entryCard.opensItem ? "Open " + (entryCard.entry.summary || entryCard.entry.appName || "notification") : ""
                        onClicked: root.invoke(entryCard.entry, "default")
                        onKeyboardActivated: root.invoke(entryCard.entry, "default")
                    }
                }
            }

            Item {
                anchors.centerIn: parent
                width: parent.width - 40
                height: emptyColumn.implicitHeight
                visible: root.entries.length === 0

                Column {
                    id: emptyColumn
                    anchors.centerIn: parent
                    spacing: Theme.gap

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "\uf0f3"
                        color: Theme.m3OnSurfaceVariant
                        font.family: Theme.font
                        font.pixelSize: 28
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.query === "" ? "No notifications" : "No matches"
                        color: Theme.m3OnSurface
                        font.family: Theme.font
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.query === "" ? "You're all caught up." : "Try a different search."
                        color: Theme.m3OnSurfaceVariant
                        font.family: Theme.font
                        font.pixelSize: Theme.captionSize
                    }
                }
            }
        }

    }
}
