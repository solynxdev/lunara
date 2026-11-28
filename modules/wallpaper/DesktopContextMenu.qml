import Quickshell
import "../.."
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

PopupWindow {
    id: root

    required property string screenName
    readonly property bool requested: Ui.desktopMenuOpen && Ui.desktopMenuScreen === screenName
    readonly property bool available: requested && !Lock.active && !Ui.isFullscreenOn(screenName)
    property real presence: visible ? 1 : 0

    implicitWidth: 256 + 2 * Theme.gap
    implicitHeight: menu.implicitHeight + 2 * Theme.gap
    grabFocus: true
    color: "transparent"
    mask: menuMask
    Region {
        id: menuMask
        item: menu
        radius: Theme.radiusMenu
    }
    BackgroundEffect.blurRegion: Config.blurSurfaces ? menuMask : null

    anchor.rect.x: Math.max(0, Math.min(Ui.desktopMenuX - Theme.gap, (anchor.window?.width ?? 0) - implicitWidth))
    anchor.rect.y: Math.max(0, Math.min(Ui.desktopMenuY - Theme.gap, (anchor.window?.height ?? 0) - implicitHeight))

    onAvailableChanged: {
        if (available)
            visible = true;
        else if (visible)
            visible = false;
        if (requested && !available)
            Ui.closeDesktopMenu();
    }

    Behavior on presence {
        enabled: root.visible
        NumberAnimation {
            duration: Motion.contentIn
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.quickOut
        }
    }

    onVisibleChanged: {
        if (visible) {
            Qt.callLater(() => {
                if (root.visible && menuItems.itemAt(0))
                    menuItems.itemAt(0).keyboardTarget.forceActiveFocus();
            });
        } else if (requested) {
            Ui.closeDesktopMenu();
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.visible
        onActivated: Ui.closeDesktopMenu()
    }

    GlassCard {
        id: menu
        elevated: true
        anchors.centerIn: parent
        width: root.implicitWidth - 2 * Theme.gap
        implicitHeight: column.implicitHeight + 2 * Theme.gap
        radius: Theme.radiusMenu
        opacity: root.presence
        transform: Translate { y: -Theme.spaceXSmall * (1 - root.presence) }

        ColumnLayout {
            id: column
            anchors.fill: parent
            anchors.margins: Theme.gap
            spacing: Theme.spaceXSmall

            Repeater {
                id: menuItems
                model: (Ui.desktopMenuWidget ? [
                    { label: "Widget Settings…", glyph: "\uf013", action: "widget" }
                ] : []).concat([
                    { label: "Change Wallpaper…", glyph: "\uf03e", action: "switcher" },
                    { label: "Shuffle Wallpaper", glyph: "\uf074", action: "shuffle" },
                    { label: "Open Widgets", glyph: "\uf009", action: "widgets" }
                ])

                delegate: Squircle {
                    id: menuItem
                    required property var modelData
                    property alias keyboardTarget: hit
                    function activate() {
                        const targetScreen = root.screenName;
                        const widget = Ui.desktopMenuWidget;
                        Ui.closeDesktopMenu();
                        if (modelData.action === "switcher")
                            Ui.openWallpaper(targetScreen);
                        else if (modelData.action === "shuffle")
                            Wallpaper.random();
                        else
                            Ui.openEditor("desktop", targetScreen, "objects", "",
                                modelData.action === "widget" ? widget : "", modelData.action === "widget" && Ui.desktopMenuSpanning);
                    }
                    enabled: modelData.action !== "shuffle" || Wallpaper.files.length > 1
                    opacity: enabled ? 1 : 0.55
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.controlHeight
                    radius: Theme.radiusCard
                    color: hit.containsMouse ? Theme.glassPanelHover : Theme.glassPanel
                    Behavior on color { ColorAnimation { duration: Motion.fast } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spaceSmall
                        anchors.rightMargin: Theme.spaceSmall
                        spacing: Theme.gap
                        Text {
                            text: modelData.glyph
                            color: Theme.m3OnSurfaceVariant
                            font.family: Theme.iconFont
                            font.pixelSize: Theme.labelSize
                        }
                        Text {
                            Layout.fillWidth: true
                            text: modelData.label
                            color: Theme.m3OnSurface
                            font.family: Theme.font
                            font.pixelSize: Theme.bodySize
                        }
                        Text {
                            visible: modelData.action !== "shuffle"
                            text: "›"
                            color: Theme.m3OnSurfaceVariant
                            font.pixelSize: Theme.bodySize
                        }
                    }

                    TouchArea {
                        id: hit
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        actionName: menuItem.modelData.label
                        onClicked: menuItem.activate()
                        onKeyboardActivated: menuItem.activate()
                    }
                }
            }
        }
    }
}
