import Quickshell
import "../.."
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

// A small, non-modal menu attached to the desktop surface. Its input mask is
// only the menu rectangle, so normal application interaction stays untouched.
PanelWindow {
    id: root

    required property var modelData
    readonly property string screenName: modelData ? String(modelData.name) : ""
    readonly property bool onThisScreen: Ui.desktopMenuScreen === screenName
    property real presence: visible ? 1 : 0

    screen: modelData
    implicitWidth: 256 + 2 * Theme.gap
    implicitHeight: menu.implicitHeight + 2 * Theme.gap
    visible: Ui.desktopMenuOpen && onThisScreen && !Ui.isFullscreenOn(screenName)
    focusable: root.visible
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {
        id: menuMask
        item: Ui.desktopMenuOpen && root.onThisScreen ? menu : null
        radius: Theme.radiusMenu
    }
    BackgroundEffect.blurRegion: Config.blurSurfaces ? menuMask : null

    anchors {
        top: true
        left: true
    }
    margins {
        left: Math.max(0, Math.min(Ui.desktopMenuX - Theme.gap, modelData.width - root.implicitWidth))
        top: Math.max(0, Math.min(Ui.desktopMenuY - Theme.gap, modelData.height - root.implicitHeight))
    }

    Behavior on presence {
        enabled: root.visible
        NumberAnimation {
            duration: Motion.contentIn
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.quickOut
        }
    }

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "lunara-desktop-menu"
    WlrLayershell.keyboardFocus: root.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    HyprlandFocusGrab {
        active: root.visible
        windows: [root]
        onCleared: Ui.closeDesktopMenu()
    }

    onVisibleChanged: {
        if (visible)
            Qt.callLater(() => {
                if (root.visible && menuItems.itemAt(0))
                    menuItems.itemAt(0).keyboardTarget.forceActiveFocus();
            });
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
        transform: TrackedStretch {
            subject: menu
            offset: Qt.point(0, -Theme.spaceXSmall * (1 - root.presence))
            amount: Motion.cardStretch
            fullSpeed: Motion.controlStretchSpeed / 4
        }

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
