import Quickshell
import "../.."
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Effects
import "BlurFootprint.js" as BlurFootprint

// One full-screen layer per monitor, below every window. This replaces a
// separate wallpaper daemon and follows the same current image everywhere.
PanelWindow {
    id: root

    required property var modelData
    readonly property string outputName: modelData?.name || ""
    readonly property var editor: Ui.desktopEditor?.screenName === outputName ? Ui.desktopEditor : null
    readonly property var spanEditor: Ui.desktopEditor?.spanning ? Ui.desktopEditor : null
    readonly property bool editorStage: !!editor || !!spanEditor || Ui.wallpaperStageScreen === outputName
    readonly property string shownPath: Wallpaper.visiblePath
    readonly property rect widgetBounds: Wallpaper.desktopBounds
    readonly property bool spanEnabled: Config.desktopSpanWidgets && !!monitor
        && !monitor.lastIpcObject?.disabled && (!monitor.lastIpcObject?.mirrorOf || monitor.lastIpcObject.mirrorOf === "none")
        && widgetBounds.width > 0 && widgetBounds.height > 0

    screen: modelData
    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    readonly property bool editorSuspended: editorStage && Ui.launcherOpen
    mask: editorSuspended ? noInput : null
    Region { id: noInput }
    readonly property bool widgetFocus: widgets.wantsKeyboardFocus || (spanWidgets.item?.wantsKeyboardFocus ?? false)
    readonly property bool detachedWidgets: Config.blurDesktopWidgets && !editorStage && !Lock.active
        && (widgets.hasVisibleWidgets || (spanWidgets.item?.hasVisibleWidgets ?? false))
    focusable: !editorSuspended && !detachedWidgets && widgetFocus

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
    readonly property bool videoEnabled: !Config.reduceMotion && Wallpaper.isVideo(shownPath)
        && !(editor ? editor.value("wallpaperReducedMotion") : Config.wallpaperReducedMotion)
    readonly property bool outputAwake: monitor && monitor.lastIpcObject.dpmsStatus !== false
        && monitor.lastIpcObject.disabled !== true
    readonly property bool outputFullscreen: outputAwake && (Hyprland.toplevels.values || []).some(window =>
        window.workspace === monitor.activeWorkspace && (Number(window.lastIpcObject.fullscreen) & 2) !== 0)
    readonly property var windowSnowLedges: {
        const ledges = [];
        if (!snow.interactions || editorStage)
            return ledges;

        const workspaces = new Set();
        for (const output of Hyprland.monitors.values) {
            workspaces.add(output.activeWorkspace?.id);
            const special = output.lastIpcObject.specialWorkspace?.id;
            if (special)
                workspaces.add(special);
        }

        for (const window of Hyprland.toplevels.values) {
            const data = window.lastIpcObject;
            if (data.mapped !== true || data.hidden || (!data.pinned && !workspaces.has(data.workspace?.id))
                    || !data.at || !data.size)
                continue;

            const x = data.at[0] - desktopOrigin.x;
            const y = data.at[1] - desktopOrigin.y;
            const right = x + data.size[0];
            if (right > 0 && x < width && y > 0 && y < height)
                ledges.push({ id: "window/" + window.address, x1: x, x2: right, y1: y, y2: y });
        }
        return ledges;
    }

    WallpaperStill {
        id: still
        anchors.fill: parent
        job: Wallpaper.revealJob
        imageUrl: job ? job.url : Wallpaper.stillUrl(root.shownPath)
        output: root.modelData.name
        desktopOrigin: root.desktopOrigin
        keepOnEmpty: root.videoEnabled
        shareDecode: true
    }

    WallpaperMotion {
        id: desktopVideo
        anchors.fill: parent
        path: root.shownPath
        enabledForVideo: root.videoEnabled && root.outputAwake && !Lock.active
            && (!Ui.wallpaperOpen || root.editorStage)
        mayPlay: root.outputAwake && !(root.editorStage && Ui.wallpaperPreviewPaused)
            && (root.editorStage || Config.wallpaperPlayFullscreen || !root.outputFullscreen)
            && (Wallpaper.posters[root.shownPath] === ""
                || (Wallpaper.revealJob.url === Wallpaper.stillUrl(root.shownPath) && (still.settled || still.failed)))
        loop: (root.editor ? root.editor.value("wallpaperMotion") : Config.wallpaperMotion) === "loop"
    }

    Binding {
        target: Ui
        property: "wallpaperPreviewFailed"
        when: Ui.wallpaperOpen && Ui.wallpaperStageScreen === root.outputName
        value: desktopVideo.failed
    }

    Instantiator {
        model: root.detachedWidgets ? widgets.blurTiles.concat(spanWidgets.item?.blurTiles || []) : []

        delegate: PanelWindow {
            id: widgetBlur

            required property var modelData
            readonly property rect footprint: modelData.blurBounds
            readonly property int leftEdge: Math.max(0, Math.floor(footprint.x))
            readonly property int topEdge: Math.max(0, Math.floor(footprint.y))
            readonly property int rightEdge: Math.min(root.width, Math.ceil(footprint.x + footprint.width))
            readonly property int bottomEdge: Math.min(root.height, Math.ceil(footprint.y + footprint.height))

            // Keep each blur request on its own bounded surface. Compositors can
            // resolve the appearance using the extents of a surface's region.
            screen: root.modelData
            visible: rightEdge > leftEdge && bottomEdge > topEdge
            implicitWidth: Math.max(1, rightEdge - leftEdge)
            implicitHeight: Math.max(1, bottomEdge - topEdge)
            anchors { top: true; left: true }
            margins { top: widgetBlur.topEdge; left: widgetBlur.leftEdge }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            focusable: false
            mask: Region {}

            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "lunara-widgets"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            readonly property bool cardinal: Math.abs(modelData.blurRotation % 90) < 0.001
            readonly property var bands: cardinal || !visible ? [] : BlurFootprint.bands(
                footprint, modelData.blurSize, modelData.blurRadius, modelData.blurRotation,
                leftEdge, topEdge, rightEdge, bottomEdge)

            BackgroundEffect.blurRegion: cardinal ? roundedRegion : rotatedRegion

            Region {
                id: roundedRegion
                x: Math.floor(widgetBlur.footprint.x) - widgetBlur.leftEdge
                y: Math.floor(widgetBlur.footprint.y) - widgetBlur.topEdge
                width: Math.ceil(widgetBlur.footprint.x + widgetBlur.footprint.width) - Math.floor(widgetBlur.footprint.x)
                height: Math.ceil(widgetBlur.footprint.y + widgetBlur.footprint.height) - Math.floor(widgetBlur.footprint.y)
                radius: Math.round(Math.min(widgetBlur.modelData.blurRadius, width / 2, height / 2))
            }

            Region { id: rotatedRegion }

            Instantiator {
                model: widgetBlur.bands
                delegate: Region {
                    required property rect modelData
                    x: modelData.x
                    y: modelData.y
                    width: modelData.width
                    height: modelData.height
                }
                onObjectAdded: (_, band) => rotatedRegion.regions.push(band)
            }
        }
    }

    PanelWindow {
        id: widgetWindow
        visible: root.detachedWidgets
        screen: root.modelData
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        focusable: root.widgetFocus
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "lunara-widget-content"
        WlrLayershell.keyboardFocus: focusable ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    }

    Item {
        id: composition
        parent: root.detachedWidgets ? widgetWindow.contentItem : root.contentItem
        anchors.fill: parent
        opacity: widgetPalette.item?.fading && Wallpaper.revealProgress === 0 ? 0 : 1
        layer.enabled: !!widgetPalette.item && (widgetPalette.item.liveReveal || widgetPalette.item.masking)
        layer.effect: widgetPalette.item?.live ? livePaletteEffect : staticPaletteEffect

        Component {
            id: livePaletteEffect
            LiveWallpaperPalette { controller: widgetPalette.item }
        }

        Component {
            id: staticPaletteEffect
            MultiEffect {
                maskEnabled: true
                maskSource: widgetPalette.item?.maskItem ?? null
                autoPaddingEnabled: false
            }
        }

        WidgetCanvas {
            id: widgets
            anchors.fill: parent
            stackParent: composition
            trackSnowLedges: snow.interactions
            z: -100
            scene: "desktop"
            interactive: !root.editor && !root.spanEditor
            editing: !!root.editor && !root.editor.spanning
            editor: editing ? root.editor : null
            layoutDraft: root.editor?.draftFor(root.outputName, false) ?? null
            selection: editing ? Ui.desktopSelection : ""
            onChosen: (id) => Ui.desktopWidgetChosen(id)
            screenName: root.outputName
        }

        Loader {
            id: spanWidgets
            z: -100
            active: root.spanEnabled && (!!root.spanEditor
                || Object.keys(CanvasLayout.layoutFor("desktop", CanvasLayout.spanningOutput)).length > 0)
            x: root.widgetBounds.x - root.desktopOrigin.x
            y: root.widgetBounds.y - root.desktopOrigin.y
            width: root.widgetBounds.width
            height: root.widgetBounds.height

            sourceComponent: WidgetCanvas {
                stackParent: composition
                stackOffset: Qt.point(spanWidgets.x, spanWidgets.y)
                trackSnowLedges: snow.interactions
                scene: "desktop"
                layoutOutput: CanvasLayout.spanningOutput
                screenName: root.outputName
                interactive: !root.editor && !root.spanEditor
                editing: !!root.spanEditor
                primaryEditor: root.spanEditor === root.editor
                editor: root.spanEditor
                layoutDraft: Ui.desktopEditor?.draftFor(root.outputName, true) ?? null
                selection: editing ? Ui.desktopSelection : ""
                onChosen: (id) => Ui.desktopWidgetChosen(id)
            }
        }
    }

    Loader {
        id: snow

        readonly property bool allowed: root.outputAwake && !Config.reduceMotion && !Lock.active
            && !root.outputFullscreen && (!root.editorStage || !!root.editor || !!root.spanEditor)
        readonly property bool showSnow: allowed && Config.snowParticles
        readonly property bool interactions: showSnow && Config.snowInteractions

        parent: composition.parent
        anchors.fill: parent
        z: 0.5
        active: allowed && (showSnow || opacity > 0)
        visible: active
        opacity: showSnow ? 1 : 0

        Behavior on opacity {
            enabled: snow.allowed
            NumberAnimation { duration: Motion.slow; easing.type: Motion.easeOut }
        }

        sourceComponent: DesktopSnow {
            ledges: snow.interactions
                ? root.windowSnowLedges.concat(widgets.snowLedges, spanWidgets.item?.snowLedges || [])
                : []
            visualizers: snow.interactions ? widgets.snowVisualizers.concat(spanWidgets.item?.snowVisualizers || []) : []
        }
    }

    Loader {
        id: widgetPalette
        parent: composition.parent
        anchors.fill: parent
        active: !root.editor && !root.spanEditor && !Lock.active && Config.theme === "matugen"
            && GraphicsInfo.api !== GraphicsInfo.Software && (widgets.hasVisibleWidgets || (spanWidgets.item?.hasVisibleWidgets ?? false))
        sourceComponent: WallpaperWidgetPalette {
            subject: composition
            position: root.desktopOrigin
        }
    }

    MouseArea {
        parent: composition.parent
        z: 1
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        enabled: !root.editorStage && !Lock.active
        onClicked: (mouse) => {
            const shared = spanWidgets.item?.widgetAt(mouse.x - spanWidgets.x, mouse.y - spanWidgets.y);
            const local = widgets.widgetAt(mouse.x, mouse.y);
            const hit = shared && (!local || shared.z > local.z) ? shared : local;
            Ui.openDesktopMenu(root.outputName, mouse.x, mouse.y, hit?.modelData || "", !!hit && hit === shared);
        }
    }

    DesktopContextMenu {
        screenName: root.outputName
        anchor.window: root.detachedWidgets ? widgetWindow : root
    }
}
