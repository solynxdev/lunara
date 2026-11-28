pragma ComponentBehavior: Bound
import "../.."
import QtQuick

Item {
    id: root

    required property string scene
    property string screenName: ""
    property var editor: null
    property string selection: ""
    property bool interactive: true
    signal chosen(string id)

    readonly property var draft: editor ? editor.draft : null
    readonly property var order: SurfaceLayout.order(scene, screenName, draft)
    readonly property real inset: Math.min(Theme.gap, width * 0.06)
    readonly property real gap: Math.min(Theme.spaceXSmall, width / Math.max(1, order.length * 5))
    readonly property var row: {
        const widths = order.map(id => SurfaceLayout.stripWidth(scene, id, screenName, draft));
        const total = widths.reduce((sum, size) => sum + size, 0);
        const available = Math.max(0, width - 2 * inset - Math.max(0, widths.length - 1) * gap);
        const ratio = total > 0 ? available / total : 0;
        let x = inset;
        return widths.map(size => {
            const slot = { x, width: size * ratio };
            x += slot.width + gap;
            return slot;
        });
    }

    property string movingId: ""
    property int dropIndex: -1

    function indexAt(x, movedId) {
        let target = 0;
        for (let i = 0; i < row.length; i++) {
            if (order[i] !== movedId && x > row[i].x + row[i].width / 2)
                target++;
        }
        return target;
    }

    Repeater {
        model: CanvasLayout.instanceKey(root.scene, root.draft, root.screenName).split("|")

        delegate: Item {
            id: chip

            required property string modelData
            readonly property int position: root.order.indexOf(modelData)
            readonly property var slot: root.row[position]
            readonly property bool moving: root.movingId === modelData
            property real offset: 0

            visible: position >= 0
            x: (slot?.x || 0) + offset
            width: slot?.width || 0
            height: root.height
            z: moving ? 2 : 0

            Behavior on x {
                enabled: !!root.editor && !chip.moving
                NumberAnimation { duration: Motion.normal; easing.type: Motion.easeOut }
            }

            Loader {
                id: face
                anchors.fill: parent
                anchors.topMargin: root.scene === "expanded" ? Math.min(6, chip.height / 6) : 0
                anchors.bottomMargin: anchors.topMargin
                active: chip.visible
                transform: DragWobble {
                    subject: face
                    sample: Qt.point(chip.x, 0)
                    dragging: reorder.active
                }
                sourceComponent: SurfaceWidgetFace {
                    kind: CanvasLayout.definition(chip.modelData, root.scene).kind
                    scene: root.scene
                    options: CanvasLayout.state(root.scene, chip.modelData, root.draft, root.screenName).options
                    screenName: root.screenName
                    interactive: root.interactive && !root.editor
                }
            }

            Rectangle {
                anchors.fill: face
                radius: height / 2
                visible: !!root.editor && (root.selection === chip.modelData || hover.hovered)
                color: chip.moving ? Theme.glassPanelHover : "transparent"
                border.width: root.selection === chip.modelData ? 2 : 1
                border.color: root.selection === chip.modelData ? Theme.m3Primary : Theme.glassBorder
            }

            HoverHandler {
                id: hover
                enabled: !!root.editor
                cursorShape: Qt.OpenHandCursor
            }

            TapHandler {
                enabled: !!root.editor
                onTapped: root.chosen(chip.modelData)
            }

            DragHandler {
                id: reorder
                enabled: !!root.editor
                target: null
                yAxis.enabled: false
                cursorShape: Qt.ClosedHandCursor

                onActiveTranslationChanged: {
                    if (!active || !chip.slot)
                        return;
                    const pointer = root.mapFromItem(null, centroid.scenePosition);
                    const start = root.mapFromItem(null, centroid.scenePressPosition);
                    chip.offset = Util.clamp(pointer.x - start.x, -chip.slot.x,
                        root.width - chip.slot.x - chip.width);
                    root.dropIndex = root.indexAt(chip.slot.x + chip.width / 2 + chip.offset, chip.modelData);
                }

                onActiveChanged: {
                    if (active) {
                        commit.stop();
                        root.movingId = chip.modelData;
                        root.dropIndex = chip.position;
                        root.chosen(chip.modelData);
                    } else if (chip.moving) {
                        commit.restart();
                    }
                }

                onCanceled: {
                    commit.stop();
                    root.movingId = "";
                    root.dropIndex = -1;
                    chip.offset = 0;
                }
            }

            Timer {
                id: commit
                interval: 0
                onTriggered: {
                    const target = root.dropIndex;
                    root.movingId = "";
                    root.dropIndex = -1;
                    chip.offset = 0;
                    if (root.editor)
                        root.editor.moveStripWidget(chip.modelData, target);
                }
            }
        }
    }

    Rectangle {
        readonly property int source: root.order.indexOf(root.movingId)
        readonly property int target: root.dropIndex
        readonly property var slot: root.row[target]

        visible: source >= 0 && target >= 0 && source !== target && !!slot
        x: slot ? (target < source ? slot.x : slot.x + slot.width) - width / 2 : 0
        y: Theme.spaceXSmall
        width: 2
        height: Math.max(0, parent.height - 2 * y)
        radius: 1
        z: 3
        color: Theme.m3Primary
    }
}
