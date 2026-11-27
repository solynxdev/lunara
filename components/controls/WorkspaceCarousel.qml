import "../.."
import QtQuick

FocusScope {
    id: root

    property int activeIndex: 0
    property int totalSlots: 10
    property bool draggable: false
    property bool presenting: true
    property int entryIndex: -1
    property var occupied: (index) => false
    property string groupLabel: ""
    signal selected(int index)

    property int pendingIndex: -1
    property int pendingFrom: -1
    property real dragPosition: 0
    property real grabPosition: 0
    property int dragTarget: -1
    property bool canceledDrag: false
    property bool trackingDrag: false
    property bool wasPresenting: false
    readonly property int slotsPerGroup: 10
    property int confirmedIndex: Util.clamp(activeIndex, 0, totalSlots - 1)
    readonly property int displayIndex: pendingIndex >= 0 && pendingFrom === confirmedIndex ? pendingIndex : confirmedIndex
    readonly property int groupStart: Math.floor(displayIndex / slotsPerGroup) * slotsPerGroup
    readonly property int releaseIndex: Util.clamp(Math.round(dragPosition), 0, totalSlots - 1)
    readonly property int visibleGroup: trackingDrag ? Math.floor(releaseIndex / slotsPerGroup) * slotsPerGroup : groupStart

    implicitWidth: 288
    implicitHeight: 32
    activeFocusOnTab: draggable
    Accessible.role: Accessible.List
    Accessible.name: groupLabel ? "Workspaces, " + groupLabel : "Workspaces"

    function select(index) {
        const next = Util.clamp(index, 0, totalSlots - 1);
        if (!draggable) {
            selected(next);
            return;
        }
        if (next === displayIndex)
            return;

        pendingFrom = confirmedIndex;
        pendingIndex = next;
        confirmation.restart();
        selected(next);
    }

    Component.onCompleted: syncTimer.restart()
    onActiveIndexChanged: syncTimer.restart()
    onTotalSlotsChanged: syncTimer.restart()
    onPresentingChanged: {
        if (!presenting)
            wasPresenting = false;
        syncTimer.restart();
    }

    Timer {
        id: syncTimer
        interval: 0
        onTriggered: root.syncActiveIndex()
    }

    function syncActiveIndex() {
        const incoming = Util.clamp(activeIndex, 0, totalSlots - 1);
        const external = incoming !== confirmedIndex && incoming !== pendingIndex;
        confirmedIndex = incoming;
        if (pendingFrom !== confirmedIndex) {
            pendingIndex = -1;
            confirmation.stop();
        }
        if (external && (drag.active || dragTarget >= 0)) {
            canceledDrag = true;
            dragTarget = -1;
            trackingDrag = false;
        }
        if (!presenting || !wasPresenting)
            arc.startAt(presenting ? entryIndex : -1);
        wasPresenting = presenting;
    }

    function advanceDrag() {
        if (dragTarget < 0 || pendingIndex >= 0)
            return;
        if (confirmedIndex === dragTarget) {
            if (!drag.active) {
                dragTarget = -1;
                trackingDrag = false;
            }
            return;
        }
        select(confirmedIndex + Math.sign(dragTarget - confirmedIndex));
    }

    Timer {
        interval: 75
        repeat: true
        running: root.dragTarget >= 0
        onTriggered: root.advanceDrag()
    }

    Keys.onLeftPressed: if (draggable) select(displayIndex - 1)
    Keys.onRightPressed: if (draggable) select(displayIndex + 1)
    Keys.onPressed: (event) => {
        if (!draggable || (event.key !== Qt.Key_Home && event.key !== Qt.Key_End))
            return;
        select(groupStart + (event.key === Qt.Key_Home ? 0 : slotsPerGroup - 1));
        event.accepted = true;
    }

    Timer {
        id: confirmation
        interval: Motion.osd
        onTriggered: {
            root.pendingIndex = -1;
            root.dragTarget = -1;
            root.trackingDrag = false;
            root.canceledDrag = true;
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -Theme.spaceXSmall
        radius: height / 2
        color: "transparent"
        border.color: Theme.m3Primary
        border.width: 1
        visible: root.draggable && root.activeFocus
    }

    ArcSelector {
        id: arc
        anchors.fill: parent
        clip: true
        markerHeight: Math.max(1, Math.min(27, root.height - 5))
        bend: Math.min(5, root.height / 6)
        visibleEachSide: 5
        count: root.totalSlots
        numbersPerGroup: root.slotsPerGroup
        currentIndex: root.displayIndex
        releaseIndex: root.trackingDrag ? root.releaseIndex : -1
        numbered: true
        labelPrefix: "Workspace "
        occupied: root.occupied
        previewOffset: root.trackingDrag ? root.dragPosition - root.displayIndex : 0
        tracking: root.trackingDrag
        onSelected: (index) => root.select(index)
    }

    WheelHandler {
        enabled: root.draggable
        acceptedDevices: PointerDevice.Mouse
        target: null
        onWheel: (event) => {
            const delta = event.angleDelta.y;
            if (delta !== 0)
                root.select(root.displayIndex + (delta > 0 ? -1 : 1));
        }
    }

    DragHandler {
        id: drag
        enabled: root.draggable
        target: null
        yAxis.enabled: false
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.ClosedHandCursor

        onActiveChanged: {
            if (active) {
                root.canceledDrag = false;
                root.grabPosition = arc.center;
                root.dragPosition = root.grabPosition;
                root.dragTarget = root.releaseIndex;
                root.trackingDrag = true;
                root.forceActiveFocus(Qt.MouseFocusReason);
            } else {
                if (root.canceledDrag) {
                    root.dragTarget = -1;
                    root.trackingDrag = false;
                } else {
                    root.dragTarget = root.releaseIndex;
                    root.dragPosition = root.dragTarget;
                }
            }
        }

        onCanceled: root.canceledDrag = true

        onActiveTranslationChanged: {
            if (!active || root.canceledDrag)
                return;
            const position = root.grabPosition - activeTranslation.x / Math.max(1, arc.step);
            const bounded = Util.clamp(position, 0, root.totalSlots - 1);
            root.dragPosition = bounded + Motion.rubberBand(position - bounded, 0.55);
            root.dragTarget = root.releaseIndex;
        }
    }
}
