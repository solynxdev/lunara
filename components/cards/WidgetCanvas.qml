pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Services.Mpris
import "../.."
import QtQuick

Item {
    id: root

    property string scene: "desktop"
    property bool editing: false
    property bool primaryEditor: true
    readonly property bool shared: layoutOutput === CanvasLayout.spanningOutput
    property var editor: null
    property bool interactive: false
    property string screenName: ""
    property string layoutOutput: screenName
    property string selection: ""
    property Item stackParent: null
    property point stackOffset: Qt.point(0, 0)
    property bool trackSnowLedges: false
    readonly property var snowLedges: {
        const ledges = [];
        if (!trackSnowLedges)
            return ledges;

        for (let index = 0; index < items.count; index++) {
            const widget = items.itemAt(index);
            if (widget?.item && widget.layout.visible && widget.layout.opacity > 0)
                ledges.push(...widget.snowTopEdges());
        }
        return ledges;
    }
    readonly property var snowVisualizers: {
        const visualizers = [];
        if (!trackSnowLedges || GraphicsInfo.api === GraphicsInfo.Software)
            return visualizers;
        for (let index = 0; index < items.count; index++) {
            const widget = items.itemAt(index);
            if (widget?.item && widget.definition?.kind === "visualizer" && widget.layout.visible && widget.layout.opacity > 0) {
                const visualizer = widget.snowVisualizer();
                if (visualizer)
                    visualizers.push(visualizer);
            }
        }
        return visualizers;
    }
    readonly property var blurTiles: {
        const tiles = [];
        for (let index = 0; index < items.count; index++) {
            const item = items.itemAt(index);
            if (item?.hasBlurBackdrop)
                tiles.push(item);
        }
        return tiles;
    }
    signal chosen(string id)
    readonly property bool hasVisibleWidgets: {
        for (let index = 0; index < items.count; index++) {
            if (items.itemAt(index)?.layout.visible)
                return true;
        }
        return false;
    }
    readonly property bool wantsKeyboardFocus: {
        for (let index = 0; index < items.count; index++) {
            if (items.itemAt(index)?.item?.wantsKeyboardFocus)
                return true;
        }
        return false;
    }

    property point snapGuide: Qt.point(-1, -1)

    Binding {
        target: root.editor
        property: "geometrySource"
        when: root.editing && root.primaryEditor && root.editor !== null && root.scene !== "lock"
        value: root
    }

    function geometryFor(id, scale = 1) {
        for (let index = 0; index < items.count; index++) {
            const widget = items.itemAt(index);
            if (widget?.item && widget.modelData === id) {
                return {
                    x: widget.x * scale, y: widget.y * scale,
                    width: widget.width * scale, height: widget.height * scale,
                    originX: widget.baseX * scale, originY: widget.baseY * scale,
                    nominalWidth: widget.nominalWidth * scale, nominalHeight: widget.nominalHeight * scale,
                    viewportWidth: root.width * scale, viewportHeight: root.height * scale
                };
            }
        }
        return null;
    }

    function alignmentTargets(except) {
        const targets = { x: [], y: [] };
        for (let index = 0; index < items.count; index++) {
            const widget = items.itemAt(index);
            if (!widget?.item || widget.modelData === except || !widget.layout.visible)
                continue;
            targets.x.push(widget.x, widget.x + widget.width / 2, widget.x + widget.width);
            targets.y.push(widget.y, widget.y + widget.height / 2, widget.y + widget.height);
        }
        return targets;
    }

    Loader {
        anchors.fill: parent
        active: root.editing
        z: -21
        sourceComponent: EditorGrid {
            showGrid: root.scene !== "lock" && !!root.editor?.gridEnabled
            guide: root.snapGuide
        }
    }

    function widgetAt(x, y) {
        let hit = null;
        for (let index = 0; index < items.count; index++) {
            const widget = items.itemAt(index);
            if (!widget?.item || !widget.layout.visible || (hit && widget.z < hit.z))
                continue;
            const point = widget.mapFromItem(root, x, y);
            if (widget.contains(point))
                hit = widget;
        }
        return hit;
    }

    readonly property size reference: SurfaceLayout.isSurface(scene) ? SurfaceLayout.size(scene) : Qt.size(1280, 720)
    readonly property real fit: Math.min(width / reference.width, height / reference.height)
    property var layoutDraft: editor ? editor.draft : null
    readonly property string instances: CanvasLayout.instanceKey(scene, layoutDraft, layoutOutput)
    readonly property var player: {
        const players = Mpris.players.values || [];
        return players.find(player => player.isPlaying) || players[0] || null;
    }

    SystemClock {
        id: clock
        enabled: root.visible && root.instances.split("|").some(id => {
            const state = CanvasLayout.state(root.scene, id, root.layoutDraft, root.layoutOutput);
            const kind = CanvasLayout.definition(id, root.scene).kind;
            return state.visible && kind === "dateWidget";
        })
        precision: Config.clockShowSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    function activateWidget(key) {
        if (key === "notifications")
            Ui.openNotifications(screenName);
        else if (key === "weather")
            Ui.openSettings("wallpaper/canvas", screenName);
        else
            Ui.openDashboard(screenName);
    }

    Repeater {
        id: items
        model: root.instances.split("|")
        delegate: Loader {
            id: object

            required property string modelData
            readonly property var definition: CanvasLayout.definition(modelData, root.scene)
            readonly property size dimensions: CanvasLayout.dimensions(definition, layout.style)
            readonly property var layout: CanvasLayout.state(root.scene, modelData, root.layoutDraft, root.layoutOutput)
            readonly property bool stretchable: CanvasLayout.flexible(definition, layout.style)
            readonly property real nominalWidth: dimensions.width * root.fit
            readonly property real nominalHeight: dimensions.height * root.fit
            readonly property real maxScaleX: root.width / Math.max(1, nominalWidth)
            readonly property real maxScaleY: root.height / Math.max(1, nominalHeight)
            readonly property var preview: root.shared && root.editor?.widgetPreview?.id === modelData
                && root.editor.widgetPreview.output !== root.screenName ? root.editor.widgetPreview : null
            readonly property real horizontalScale: (layout.fillWidth ? maxScaleX
                : stretchable ? Math.min(layout.scaleX, maxScaleX) : layout.scaleX) + (preview?.width ?? item?.dragWidth ?? 0)
            readonly property real verticalScale: (layout.fillHeight ? maxScaleY
                : stretchable ? Math.min(layout.scaleY, maxScaleY) : layout.scaleY) + (preview?.height ?? item?.dragHeight ?? 0)
            readonly property real baseX: root.width * definition.x
            readonly property real baseY: root.height * definition.y
            readonly property real dx: preview?.x ?? item?.dragX ?? 0
            readonly property real dy: preview?.y ?? item?.dragY ?? 0

            property bool demandRegistered: false
            readonly property bool needsData: visible && layout.visible
                && ((definition.kind === "resources" && GraphicsInfo.api === GraphicsInfo.Software)
                    || definition.kind === "weather")

            function updateDemand() {
                if (needsData === demandRegistered)
                    return;
                demandRegistered = needsData;
                CanvasData.changeDemand(definition.kind, demandRegistered ? 1 : -1);
            }

            Component.onCompleted: updateDemand()
            onNeedsDataChanged: updateDemand()
            Component.onDestruction: {
                if (demandRegistered)
                    CanvasData.changeDemand(definition.kind, -1);
            }

            active: layout.visible || (root.editing && root.selection === modelData)
            width: nominalWidth * horizontalScale
            height: nominalHeight * verticalScale
            readonly property real layoutX: Util.clamp(baseX + layout.x * root.width, 0, Math.max(0, root.width - width))
            readonly property real layoutY: Util.clamp(baseY + layout.y * root.height, 0, Math.max(0, root.height - height))
            readonly property point origin: root.shared
                ? Wallpaper.visibleWidgetOrigin(layoutX, layoutY, width, height) : Qt.point(layoutX, layoutY)
            x: Util.clamp(origin.x + dx, 0, Math.max(0, root.width - width))
            y: Util.clamp(origin.y + dy, 0, Math.max(0, root.height - height))
            rotation: layout.angle + (preview?.angle ?? item?.dragAngle ?? 0)
            // mapToItem reads transforms without subscribing to their changes.
            readonly property var snowPose: root.trackSnowLedges
                ? { x, y, width, height, rotation, translation: root.stackOffset, wobble: item?.snowWobble }
                : null

            function snowVisualizer() {
                const pose = snowPose;
                const source = item?.snowFace?.faceLimits?.snowBars;
                if (!source?.visible || !pose || pose.width <= 0 || pose.height <= 0)
                    return null;

                const target = root.stackParent ?? root;
                const origin = source.mapToItem(target, 0, 0);
                const right = source.mapToItem(target, source.width, 0);
                const bottom = source.mapToItem(target, 0, source.height);
                const corner = source.mapToItem(target, source.width, source.height);
                const affine = Math.abs(corner.x - right.x - bottom.x + origin.x) < 0.01
                    && Math.abs(corner.y - right.y - bottom.y + origin.y) < 0.01;
                const xx = (right.x - origin.x) / source.width;
                const xy = (bottom.x - origin.x) / source.height;
                const yx = (right.y - origin.y) / source.width;
                const yy = (bottom.y - origin.y) / source.height;
                return { id: root.layoutOutput + "/" + modelData, source, target, origin,
                    xx, xy, yx, yy, affine,
                    axisAligned: affine && xx > 0 && yy > 0 && Math.abs(xy) < 0.00001 && Math.abs(yx) < 0.00001 };
            }

            function snowTopEdges() {
                const pose = snowPose;
                const outline = item?.snowFace?.snowOutline();
                if (!outline || !pose || pose.width <= 0 || pose.height <= 0)
                    return [];
                const target = root.stackParent ?? root;
                const points = outline.surface
                    ? outline.points.map(point => outline.surface.mapToItem(target, point.x, point.y))
                    : outline.points.map(point => item.snowFrame.mapToItem(target, point.x * width / 100, point.y * height / 100));

                const ledges = [];
                for (let index = 0; index < points.length; index++) {
                    const first = points[index];
                    const second = points[(index + 1) % points.length];
                    if (second.x - first.x > 0.01)
                        ledges.push({ id: root.layoutOutput + "/" + modelData + "/" + index,
                            x1: first.x, x2: second.x, y1: first.y, y2: second.y });
                }
                return ledges;
            }

            readonly property var backdrop: item?.blurBackdrop ?? null
            readonly property bool hasBlurBackdrop: layout.visible && layout.opacity > 0 && !!backdrop
                && backdrop.visible && backdrop.color.a > 0 && backdrop.color.a < 1
            readonly property real backdropScale: item?.faceScale ?? 1
            readonly property real backdropAngle: rotation + (backdrop?.rotation ?? 0)
            readonly property size blurSize: Qt.size((backdrop?.width ?? 0) * backdropScale,
                (backdrop?.height ?? 0) * backdropScale)
            readonly property real blurRadius: Math.min((backdrop?.radius ?? 0) * backdropScale,
                blurSize.width / 2, blurSize.height / 2)
            readonly property bool blurIsCircle: Math.abs(blurSize.width - blurSize.height) < 0.01
                && Math.abs(blurSize.width / 2 - blurRadius) < 0.01
            readonly property real blurRotation: blurIsCircle ? 0 : backdropAngle
            readonly property rect blurBounds: {
                if (!hasBlurBackdrop)
                    return Qt.rect(0, 0, 0, 0);
                const angle = blurRotation * Math.PI / 180;
                const cos = Math.abs(Math.cos(angle));
                const sin = Math.abs(Math.sin(angle));
                const innerWidth = blurSize.width - 2 * blurRadius;
                const innerHeight = blurSize.height - 2 * blurRadius;
                const glassWidth = cos * innerWidth + sin * innerHeight + 2 * blurRadius;
                const glassHeight = sin * innerWidth + cos * innerHeight + 2 * blurRadius;
                const center = backdrop.mapToItem(object, backdrop.width / 2, backdrop.height / 2);
                const offsetX = center.x - width / 2;
                const offsetY = center.y - height / 2;
                const radians = rotation * Math.PI / 180;
                return Qt.rect(x + root.stackOffset.x + (width - glassWidth) / 2
                        + offsetX * Math.cos(radians) - offsetY * Math.sin(radians),
                    y + root.stackOffset.y + (height - glassHeight) / 2
                        + offsetX * Math.sin(radians) + offsetY * Math.cos(radians),
                    glassWidth, glassHeight);
            }

            parent: root.stackParent || root
            z: layout.layer + (root.stackParent && !root.shared ? 0.01 : 0)
                + (root.editing && root.selection === modelData ? 100 : 0)
            transform: Translate { x: root.stackOffset.x; y: root.stackOffset.y }

            sourceComponent: Item {
                id: tile
                readonly property real dragX: handle.offsetX + handle.resizeX
                readonly property real dragY: handle.offsetY + handle.resizeY
                readonly property real dragAngle: handle.angleOffset
                readonly property real dragWidth: handle.widthOffset
                readonly property real dragHeight: handle.heightOffset
                readonly property var blurBackdrop: face.item?.blurBackdrop ?? null
                readonly property var snowFace: face.item?.widgetFace ?? null
                readonly property alias snowWobble: faceWobble.matrix
                readonly property alias snowFrame: face
                readonly property real faceScale: face.item?.faceScale ?? 1
                readonly property bool wantsKeyboardFocus: !!face.item?.wantsKeyboardFocus
                property real arrival: 0
                readonly property var sharedPreview: root.shared && root.editor
                    && (handle.moving || handle.resizing || dragX || dragY || dragAngle || dragWidth || dragHeight)
                    ? { id: object.modelData, output: root.screenName, x: dragX, y: dragY,
                        angle: dragAngle, width: dragWidth, height: dragHeight, grab: handle.grabPoint }
                    : null

                onSharedPreviewChanged: {
                    if (!root.shared || !root.editor)
                        return;
                    if (sharedPreview)
                        root.editor.widgetPreview = sharedPreview;
                    else if (root.editor.widgetPreview?.id === object.modelData
                            && root.editor.widgetPreview.output === root.screenName)
                        root.editor.widgetPreview = null;
                }

                opacity: (object.layout.visible ? 1 : 0.62) * arrival
                NumberAnimation on arrival {
                    from: 0
                    to: 1
                    duration: Motion.contentIn
                    easing.type: Motion.easeOut
                }
                transform: TrackedStretch {
                    subject: tile
                    samplePosition: Motion.cornerPosition(object.x, object.y,
                        tile.width, tile.height, 1, object.rotation)
                    axisRotation: object.rotation
                    amount: root.editing ? 0 : Motion.cardStretch
                }

                TouchArea {
                    id: action

                    anchors.fill: parent
                    enabled: root.interactive && (object.definition.kind === "notifications"
                        || (object.definition.kind === "mediaWidget" && ["round", "wave"].includes(object.layout.style))
                        || (object.definition.kind === "weather" && !CanvasData.coordinates))
                    feedback: false
                    hoverEnabled: true
                    actionName: ({ notifications: "Open notification history", mediaWidget: "Open media controls",
                        weather: "Set weather location" })[object.definition.kind] || ""
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activateWidget(object.definition.kind)
                    onKeyboardActivated: root.activateWidget(object.definition.kind)
                }

                HoverHandler {
                    enabled: root.interactive && !action.enabled && !object.definition.surface
                    cursorShape: Qt.PointingHandCursor
                }

                Loader {
                    id: face
                    anchors.fill: parent
                    opacity: object.layout.opacity
                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                    transform: DragWobble {
                        id: faceWobble
                        subject: face
                        sample: Qt.point(object.x, object.y)
                        angle: object.rotation
                        grab: object.preview?.grab ?? handle.grabPoint
                        dragging: handle.moving || !!object.preview
                    }
                    sourceComponent: object.definition.surface ? panelFace : ordinaryFace
                }

                Component {
                    id: panelFace
                    Item {
                        SurfaceWidgetFace {
                            anchors.centerIn: parent
                            width: parent.width / Math.max(0.01, root.fit)
                            height: parent.height / Math.max(0.01, root.fit)
                            scale: root.fit
                            kind: object.definition.kind
                            scene: root.scene
                            options: object.layout.options
                            screenName: root.screenName
                            interactive: root.interactive
                        }
                    }
                }

                Component {
                    id: ordinaryFace

                    Item {
                        readonly property alias widgetFace: loadedFace
                        readonly property alias blurBackdrop: loadedFace.blurBackdrop
                        readonly property alias faceScale: loadedFace.scale
                        readonly property alias faceLimits: loadedFace.faceLimits
                        readonly property alias wantsKeyboardFocus: loadedFace.wantsKeyboardFocus

                        WidgetFace {
                            id: loadedFace
                            anchors.centerIn: parent
                            width: nativeGeometry ? parent.width : object.dimensions.width * object.horizontalScale
                            height: nativeGeometry ? parent.height : object.dimensions.height * object.verticalScale
                            scale: nativeGeometry ? 1 : root.fit
                            kind: object.definition.kind
                            style: object.layout.style
                            options: object.layout.options
                            desktopPalette: root.scene === "desktop"
                            trackSnowOutline: root.trackSnowLedges
                            dayText: kind === "dateWidget" ? Qt.formatDate(clock.date, "d") : ""
                            dateText: kind === "dateWidget" ? Qt.formatDate(clock.date, "ddd, MMMM") : ""
                            player: kind === "mediaWidget" ? root.player : null
                            showMediaDetails: root.scene !== "lock"
                            interactive: root.interactive
                            animating: root.interactive || (root.editing && root.scene === "desktop")
                            hovered: action.containsMouse
                            pressed: action.pressed && action.containsMouse
                            focused: action.activeFocus
                            onSettingsRequested: if (root.interactive)
                                Ui.openEditor(root.scene, root.screenName, "objects", "", object.modelData, root.shared)
                            onOptionSaved: (key, value) => {
                                if (!root.interactive)
                                    return;
                                const options = Object.assign({}, object.layout.options, { [key]: value });
                                CanvasLayout.set(root.scene, object.modelData, { options }, root.layoutOutput);
                            }
                        }
                    }
                }

                CanvasHandle {
                    id: handle
                    anchors.fill: parent
                    visible: root.editing
                    enabled: visible
                    canvas: root
                    screenName: root.layoutOutput
                    editor: root.editor
                    scene: root.scene
                    objectId: object.modelData
                    independentSize: true
                    stretchable: object.stretchable
                    widgetPosition: Qt.point(object.x, object.y)
                    layoutOrigin: Qt.point(object.baseX, object.baseY)
                    nominalSize: object.dimensions
                    canvasFit: root.fit
                    faceLimits: face.item?.faceLimits || null
                    selected: root.selection === objectId
                    onChosen: (id) => root.chosen(id)
                }
            }
        }
    }
}
