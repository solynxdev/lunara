import Quickshell
import "../.."
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Effects

// One full-screen layer per monitor, below every window. This replaces a
// separate wallpaper daemon and follows the same current image everywhere.
PanelWindow {
    id: root

    required property var modelData
    readonly property var editor: Ui.desktopEditor?.screenName === widgets.screenName ? Ui.desktopEditor : null
    readonly property bool editorStage: !!editor || (Ui.wallpaperStageScreen !== "" && Ui.wallpaperStageScreen === widgets.screenName)
    readonly property string shownPath: editor ? (editor.value("wallpaper") || Wallpaper.current) : Wallpaper.current

    screen: modelData
    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    focusable: widgets.wantsKeyboardFocus

    WlrLayershell.layer: editorStage ? WlrLayer.Top : WlrLayer.Background
    WlrLayershell.namespace: "lunara-wallpaper"
    WlrLayershell.keyboardFocus: focusable ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.mantle }
            GradientStop { position: 1.0; color: Theme.base }
        }
    }

    readonly property var monitor: Hyprland.monitorFor(modelData)
    readonly property point desktopOrigin: Qt.point(monitor?.x || 0, monitor?.y || 0)
    readonly property bool videoEnabled: Wallpaper.isVideo(shownPath)
        && !(editor ? editor.value("wallpaperReducedMotion") : Config.wallpaperReducedMotion)
    readonly property bool outputAwake: monitor && monitor.lastIpcObject.dpmsStatus !== false
        && monitor.lastIpcObject.disabled !== true
    readonly property bool outputFullscreen: outputAwake && (Hyprland.toplevels.values || []).some(window =>
        window.workspace === monitor.activeWorkspace && (Number(window.lastIpcObject.fullscreen) & 2) !== 0)

    WallpaperStill {
        id: still
        anchors.fill: parent
        job: root.editor ? null : Wallpaper.revealJob
        imageUrl: job ? job.url : Wallpaper.stillUrl(root.shownPath)
        output: root.modelData.name
        desktopOrigin: root.desktopOrigin
        keepOnEmpty: root.videoEnabled
        shareDecode: true
    }

    WallpaperMotion {
        anchors.fill: parent
        path: root.shownPath
        enabledForVideo: root.videoEnabled && root.outputAwake && !Lock.active
            && (!Ui.wallpaperOpen || root.editorStage)
        mayPlay: root.outputAwake && (Config.wallpaperPlayFullscreen || !root.outputFullscreen)
            && (still.settled || still.failed || Wallpaper.posters[root.shownPath] === "")
        loop: (root.editor ? root.editor.value("wallpaperMotion") : Config.wallpaperMotion) === "loop"
    }

    // This background surface only receives input where no application window
    // covers the desktop, so right-click naturally acts as a desktop menu.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        onClicked: if (Ui.desktopMenuOpen) Ui.closeDesktopMenu()
    }
    WidgetCanvas {
        id: widgets
        anchors.fill: parent
        scene: "desktop"
        opacity: widgetPalette.item?.fading && Wallpaper.revealProgress === 0 ? 0 : 1
        layer.enabled: widgetPalette.item?.masking ?? false
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: widgetPalette.item?.maskItem ?? null
            autoPaddingEnabled: false
        }
        interactive: !root.editor
        editing: !!root.editor
        editor: root.editor
        selection: root.editor ? Ui.desktopSelection : ""
        onChosen: (id) => Ui.desktopWidgetChosen(id)
        screenName: root.modelData ? root.modelData.name : ""
    }

    Loader {
        id: widgetPalette
        anchors.fill: parent
        active: !root.editorStage && !Lock.active && Config.theme === "matugen"
            && GraphicsInfo.api !== GraphicsInfo.Software && widgets.hasVisibleWidgets
        sourceComponent: WallpaperWidgetPalette {
            subject: widgets
            position: root.desktopOrigin
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        enabled: !root.editor
        onClicked: (mouse) => Ui.openDesktopMenu(widgets.screenName, mouse.x, mouse.y, widgets.widgetAt(mouse.x, mouse.y))
    }

}
