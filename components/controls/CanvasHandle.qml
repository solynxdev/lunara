import "../.."
import QtQuick

Item {
    id: root

    required property string scene
    required property string objectId
    required property Item canvas
    property string screenName: ""
    property bool selected: false
    property var editor: null
    property real scaleOffset: 0
    property bool independentSize: false
    property bool stretchable: false
    property real widthOffset: 0
    property real heightOffset: 0
    property real resizeX: 0
    property real resizeY: 0
    property bool resizing: false
    property point widgetPosition: Qt.point(parent?.x || 0, parent?.y || 0)
    property point dragStart: Qt.point(0, 0)
    readonly property bool moving: move.active
    property point grabPoint: Qt.point(0.5, 0.5)
    readonly property real gridStep: editor?.gridEnabled && editor?.snapEnabled ? 20 : 0
    property bool canceled: false
    property point layoutOrigin: Qt.point(0, 0)
    property size nominalSize: Qt.size(1, 1)
    property real canvasFit: 1
    property var faceLimits: null
    signal chosen(string id)
    property real offsetX: 0
    property real offsetY: 0
    property real angleOffset: 0
    readonly property var model: CanvasLayout.state(scene, objectId, editor ? editor.draft : null, screenName)

    function commit(changes) {
        if (editor)
            editor.update(objectId, changes);
        else
            CanvasLayout.set(scene, objectId, changes, screenName);
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.color: root.selected ? Theme.m3Primary : Theme.m3Outline
        border.width: root.selected ? 3 : 1
        radius: Theme.radiusSm
        visible: root.selected || hover.hovered || move.active || rotate.active
        Behavior on border.color { ColorAnimation { duration: Motion.fast } }
    }

    HoverHandler { id: hover; cursorShape: Qt.SizeAllCursor }
    TapHandler { onTapped: root.chosen(root.objectId) }

    DragHandler {
        id: move
        enabled: !root.resizing
        target: null
        acceptedModifiers: Qt.NoModifier
        onActiveTranslationChanged: {
            if (!active)
                return;
            const at = root.canvas.mapFromItem(null, centroid.scenePosition);
            const start = root.canvas.mapFromItem(null, centroid.scenePressPosition);
            const targets = root.editor?.snapEnabled && !root.gridStep
                ? root.canvas.alignmentTargets(root.objectId) : { x: [], y: [] };
            const x = CanvasLayout.snapAxis(root.dragStart.x + at.x - start.x, root.width,
                root.canvas.width, targets.x, root.gridStep, !!root.editor?.snapEnabled);
            const y = CanvasLayout.snapAxis(root.dragStart.y + at.y - start.y, root.height,
                root.canvas.height, targets.y, root.gridStep, !!root.editor?.snapEnabled);
            root.canvas.snapGuide = Qt.point(x.guide, y.guide);
            root.offsetX = x.position - root.dragStart.x;
            root.offsetY = y.position - root.dragStart.y;
        }
        onActiveChanged: {
            if (active) {
                root.canceled = false;
                root.dragStart = root.widgetPosition;
                const grab = root.mapFromItem(null, centroid.scenePressPosition);
                root.grabPoint = Qt.point(Util.clamp(grab.x / Math.max(1, root.width), 0, 1),
                    Util.clamp(grab.y / Math.max(1, root.height), 0, 1));
                root.chosen(root.objectId);
                return;
            }
            Qt.callLater(() => {
                if (active)
                    return;
                if (!root.canceled && (root.offsetX !== 0 || root.offsetY !== 0)) {
                    root.commit({
                        x: (root.dragStart.x + root.offsetX - root.layoutOrigin.x) / Math.max(1, root.canvas.width),
                        y: (root.dragStart.y + root.offsetY - root.layoutOrigin.y) / Math.max(1, root.canvas.height)
                    });
                }
                root.offsetX = 0;
                root.offsetY = 0;
                root.canvas.snapGuide = Qt.point(-1, -1);
            });
        }
        onCanceled: root.canceled = true
    }

    DragHandler {
        id: rotate
        enabled: !root.resizing
        target: null
        acceptedModifiers: Qt.ShiftModifier
        onActiveTranslationChanged: {
            if (active)
                root.angleOffset = (centroid.scenePosition.x - centroid.scenePressPosition.x) * 0.65;
        }
        onActiveChanged: {
            if (active) {
                root.chosen(root.objectId);
                return;
            }
            if (root.angleOffset !== 0)
                root.commit({
                    angle: Util.clamp(root.model.angle + root.angleOffset, -180, 180)
                });
            root.angleOffset = 0;
        }
    }
    Rectangle {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: Math.min(16, root.height)
        height: width
        radius: Theme.spaceXSmall
        color: Theme.m3Primary
        visible: root.selected && !root.independentSize
        z: 1

        HoverHandler { cursorShape: Qt.SizeFDiagCursor }
        DragHandler {
            id: resize
            target: null
            onActiveTranslationChanged: {
                if (!active)
                    return;
                const span = Math.max(64, root.width + root.height);
                const delta = activeTranslation.x + activeTranslation.y;
                const step = root.gridStep;
                const change = step > 0 ? Math.round(delta / step) * step : delta;
                root.scaleOffset = Util.clamp(change / span, 0.55 - root.model.scale, 1.65 - root.model.scale);
            }
            onActiveChanged: {
                if (!active && root.scaleOffset !== 0) {
                    root.commit({ scale: root.model.scale + root.scaleOffset });
                    root.scaleOffset = 0;
                }
            }
            onCanceled: {
                root.scaleOffset = 0;
            }
        }
    }

    Repeater {
        model: root.independentSize ? [
            [-1, -1], [0, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [0, 1], [1, 1]
        ] : []

        MouseArea {
            id: edge

            required property var modelData
            readonly property int edgeX: modelData[0]
            readonly property int edgeY: modelData[1]
            property point pressPosition
            property point startAdjustment
            property point startWidgetPosition
            property size startSize
            property real startScaleX: 1
            property real startScaleY: 1

            x: (edgeX + 1) * root.width / 2 - width / 2
            y: (edgeY + 1) * root.height / 2 - height / 2
            width: Math.min(24, root.width / 2)
            height: Math.min(24, root.height / 2)
            visible: root.selected
            hoverEnabled: true
            preventStealing: true
            z: 2
            cursorShape: edgeX === 0 ? Qt.SizeVerCursor : edgeY === 0 ? Qt.SizeHorCursor
                : edgeX === edgeY ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor

            Rectangle {
                anchors.centerIn: parent
                width: edge.pressed ? 11 : edge.containsMouse ? 9 : 7
                height: width
                radius: height / 2
                color: Theme.m3Primary
                Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.easeOut } }
            }

            onPressed: (mouse) => {
                pressPosition = mapToItem(root.canvas, mouse.x, mouse.y);
                startSize = Qt.size(root.width, root.height);
                startWidgetPosition = root.widgetPosition;
                startAdjustment = Qt.point(
                    root.widgetPosition.x - root.layoutOrigin.x - root.model.x * root.canvas.width,
                    root.widgetPosition.y - root.layoutOrigin.y - root.model.y * root.canvas.height);
                startScaleX = root.width / Math.max(1, root.nominalSize.width * root.canvasFit);
                startScaleY = root.height / Math.max(1, root.nominalSize.height * root.canvasFit);
                root.resizing = true;
            }

            onPositionChanged: (mouse) => {
                if (!pressed)
                    return;
                const at = mapToItem(root.canvas, mouse.x, mouse.y);
                const dx = at.x - pressPosition.x;
                const dy = at.y - pressPosition.y;
                const angle = root.model.angle * Math.PI / 180;
                const c = Math.cos(angle);
                const s = Math.sin(angle);
                const baseW = root.nominalSize.width * root.canvasFit;
                const baseH = root.nominalSize.height * root.canvasFit;
                const face = root.faceLimits;
                const limits = {
                    minW: Math.max(baseW * 0.55, (face?.minWidth || 0) * root.canvasFit),
                    maxW: Math.min(root.stretchable ? root.canvas.width : baseW * 1.65,
                        (face?.maxWidth || Infinity) * root.canvasFit),
                    minH: Math.max(baseH * 0.55, (face?.minHeight || 0) * root.canvasFit),
                    maxH: Math.min(root.stretchable ? root.canvas.height : baseH * 1.65,
                        (face?.maxHeight || Infinity) * root.canvasFit),
                    minAspect: face?.minAspect || 0,
                    maxAspect: face?.maxAspect || Infinity
                };
                let localX = dx * c + dy * s;
                let localY = -dx * s + dy * c;
                const grid = root.gridStep;
                const aligned = Math.abs(angle) < 0.01;
                if (root.editor?.snapEnabled && (aligned || grid > 0)) {
                    const targets = grid === 0 ? root.canvas.alignmentTargets(root.objectId) : { x: [], y: [] };
                    if (edgeX !== 0) {
                        const edge = aligned ? startWidgetPosition.x + (edgeX > 0 ? startSize.width : 0)
                            : edgeX * startSize.width;
                        localX = aligned ? CanvasLayout.snapAxis(edge + localX, 0,
                            root.canvas.width, targets.x, grid, true).position - edge
                            : Math.round((edge + localX) / grid) * grid - edge;
                    }
                    if (edgeY !== 0) {
                        const edge = aligned ? startWidgetPosition.y + (edgeY > 0 ? startSize.height : 0)
                            : edgeY * startSize.height;
                        localY = aligned ? CanvasLayout.snapAxis(edge + localY, 0,
                            root.canvas.height, targets.y, grid, true).position - edge
                            : Math.round((edge + localY) / grid) * grid - edge;
                    }
                }
                const size = CanvasLayout.resizeSize(startSize, Qt.point(localX, localY),
                    Qt.point(edgeX, edgeY), limits);
                const dw = size.width - startSize.width;
                const dh = size.height - startSize.height;
                root.widthOffset = dw / baseW;
                root.heightOffset = dh / baseH;
                root.resizeX = startAdjustment.x + (edgeX * dw * c - edgeY * dh * s - dw) / 2;
                root.resizeY = startAdjustment.y + (edgeX * dw * s + edgeY * dh * c - dh) / 2;
            }

            function finish(commit) {
                if (commit && (root.widthOffset !== 0 || root.heightOffset !== 0)) {
                    root.commit({
                        x: (root.widgetPosition.x - root.layoutOrigin.x) / Math.max(1, root.canvas.width),
                        y: (root.widgetPosition.y - root.layoutOrigin.y) / Math.max(1, root.canvas.height),
                        scaleX: startScaleX + root.widthOffset,
                        scaleY: startScaleY + root.heightOffset,
                        fillWidth: root.model.fillWidth && root.widthOffset === 0,
                        fillHeight: root.model.fillHeight && root.heightOffset === 0
                    });
                }
                root.widthOffset = 0;
                root.heightOffset = 0;
                root.resizeX = 0;
                root.resizeY = 0;
                root.resizing = false;
            }

            onReleased: finish(true)
            onCanceled: finish(false)
        }
    }

}
