import Quickshell
import "../.."
import QtQuick

Item {
    id: root

    property int offset: 0
    property int direction: 1
    property bool paging: false
    property bool trackingPage: false
    property real pageDrag: 0
    property int queuedDirection: 0
    property real pageTarget: 0
    property bool stretchRows: false
    property real maximumDayHeight: Theme.spaceXLarge + Theme.spaceSmall
    property bool opensPlanner: false
    signal dateChosen(string date)
    readonly property date shown: new Date(clock.date.getFullYear(), clock.date.getMonth() + offset, 1)
    readonly property date incomingShown: new Date(
        clock.date.getFullYear(), clock.date.getMonth() + offset + direction, 1)
    readonly property var cells: buildGrid(shown)
    readonly property var incomingCells: buildGrid(incomingShown)
    readonly property var weeks: buildWeeks(shown)

    readonly property int gutter: Theme.spaceLarge
    readonly property real dayWidth: Math.max(1, (width - gutter) / 7)
    readonly property real dayHeight: stretchRows
        ? Util.clamp((height - monthViewport.y) / 6, Theme.spaceLarge, maximumDayHeight)
        : Theme.spaceLarge
    implicitWidth: 224
    implicitHeight: monthViewport.y + 6 * Theme.spaceLarge

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
        enabled: true
    }

    function buildGrid(base) {
        const first = new Date(base.getFullYear(), base.getMonth(), 1);
        const start = (first.getDay() + 6) % 7;
        const total = new Date(base.getFullYear(), base.getMonth() + 1, 0).getDate();
        const now = new Date();
        const today = now.getFullYear() === base.getFullYear()
            && now.getMonth() === base.getMonth();
        const result = [];

        for (let i = 0; i < 42; i++) {
            const day = i - start + 1;
            result.push({
                day: day >= 1 && day <= total ? day : 0,
                date: CalendarEvents.dateKey(new Date(base.getFullYear(), base.getMonth(), day)),
                today: today && day === now.getDate()
            });
        }
        return result;
    }

    // ISO week numbers belong to the Monday of each visible row. A single
    // header week number would be ambiguous while browsing another month, so
    // the gutter shows the week for every row instead.
    function isoWeek(date) {
        const d = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()));
        const day = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - day);
        const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        return Math.ceil((((d - yearStart) / 86400000) + 1) / 7);
    }

    function buildWeeks(base) {
        const first = new Date(base.getFullYear(), base.getMonth(), 1);
        const start = (first.getDay() + 6) % 7;
        const total = new Date(base.getFullYear(), base.getMonth() + 1, 0).getDate();
        const result = [];
        for (let row = 0; row < 6; row++) {
            const firstDay = row * 7 - start + 1;
            const lastDay = firstDay + 6;
            const hasDays = lastDay >= 1 && firstDay <= total;
            result.push(hasDays
                ? isoWeek(new Date(base.getFullYear(), base.getMonth(), firstDay))
                : "");
        }
        return result;
    }

    function changeMonth(delta) {
        if (trackingPage || delta === 0)
            return;
        if (paging) {
            queuedDirection = delta;
            return;
        }
        direction = delta;
        paging = true;
        pageTarget = -delta;
    }

    MotionSpring {
        id: page
        target: Qt.vector4d(root.trackingPage ? root.pageDrag : root.pageTarget, 0, 0, 0)
        response: Motion.gestureResponse
        tolerance: 0.004
        onSettled: {
            if (!root.paging)
                return;
            root.offset += root.direction;
            root.paging = false;
            root.pageTarget = 0;
            snap();
            const next = root.queuedDirection;
            root.queuedDirection = 0;
            root.changeMonth(next);
        }
    }

    Row {
        id: header
        width: parent.width
        height: Theme.spaceXLarge
        spacing: Theme.spaceXSmall

        CanvasButton {
            implicitHeight: Theme.spaceXLarge
            quiet: true
            glyph: "\uf060"
            Accessible.name: "Previous month"
            onClicked: root.changeMonth(-1)
        }

        Item {
            id: titleViewport
            width: Math.max(0, parent.width - 2 * Theme.spaceXLarge - 2 * header.spacing)
            height: parent.height
            clip: true

            Item {
                anchors.fill: parent
                transform: MotionStretch {
                    origin: Qt.point(titleViewport.width / 2, titleViewport.height / 2)
                    velocity: Qt.point(page.velocity.x * titleViewport.width, 0)
                    amount: Motion.panelStretch
                }

                Text {
                    width: titleViewport.width
                    height: titleViewport.height
                    x: page.position.x * width
                    text: Qt.formatDateTime(root.shown, "MMMM yyyy")
                    color: Theme.m3OnSurface
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                    font.weight: Font.Medium
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                Text {
                    id: incomingTitle
                    width: titleViewport.width
                    height: titleViewport.height
                    x: (page.position.x + root.direction) * width
                    text: Qt.formatDateTime(root.incomingShown, "MMMM yyyy")
                    color: Theme.m3OnSurface
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                    font.weight: Font.Medium
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }

            TouchArea {
                anchors.fill: parent
                enabled: root.opensPlanner && !root.paging
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                actionName: enabled ? "Open Calendar" : ""
                onClicked: root.dateChosen(root.offset === 0 ? CalendarEvents.today() : CalendarEvents.dateKey(root.shown))
                onKeyboardActivated: root.dateChosen(root.offset === 0 ? CalendarEvents.today() : CalendarEvents.dateKey(root.shown))
            }

        }

        CanvasButton {
            implicitHeight: Theme.spaceXLarge
            quiet: true
            glyph: "\uf061"
            Accessible.name: "Next month"
            onClicked: root.changeMonth(1)
        }
    }

    Row {
        id: weekdays
        anchors.top: header.bottom
        anchors.topMargin: Theme.gap
        width: parent.width

        Item { width: root.gutter; height: 1 }

        Repeater {
            model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
            delegate: Text {
                width: root.dayWidth
                text: modelData
                color: Theme.m3OnSurfaceVariant
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }

    component DayGrid: Grid {
        id: grid

        property var days: []

        columns: 7
        rows: 6
        columnSpacing: 0
        rowSpacing: 0

        Repeater {
            model: grid.days

            delegate: Item {
                width: root.dayWidth
                height: root.dayHeight

                Squircle {
                    width: Math.min(parent.width, parent.height)
                    height: width
                    radius: height / 2
                    anchors.centerIn: parent
                    color: modelData.today ? Theme.m3PrimaryContainer : "transparent"
                }

                Text {
                    anchors.centerIn: parent
                    text: modelData.day > 0 ? modelData.day : ""
                    color: modelData.today ? Theme.m3OnPrimaryContainer : (modelData.day > 0 ? Theme.m3OnSurface : "transparent")
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                    font.weight: modelData.today ? Font.Medium : Font.Normal
                }

                Rectangle {
                    visible: root.opensPlanner && modelData.day > 0 && CalendarEvents.eventsOn(modelData.date).length > 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 2
                    width: 3
                    height: width
                    radius: width / 2
                    color: modelData.today ? Theme.m3OnPrimaryContainer : Theme.m3Primary
                }

                TouchArea {
                    anchors.fill: parent
                    enabled: root.opensPlanner && modelData.day > 0 && !root.paging
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    actionName: enabled ? "Open " + modelData.date + " in Calendar" : ""
                    onClicked: root.dateChosen(modelData.date)
                    onKeyboardActivated: root.dateChosen(modelData.date)
                }
            }
        }
    }

    // Transition viewport for the day grid. This is the one intentional clip in
    // the calendar: the slide has to hide the outgoing page as it leaves. It is
    // not a surface, so it does not affect bug 2's no-clip rule for bars/cards.
    Item {
        id: monthViewport
        x: root.gutter
        anchors.top: weekdays.bottom
        anchors.topMargin: Theme.spaceXSmall
        width: parent.width - root.gutter
        height: 6 * root.dayHeight
        clip: true

        DragHandler {
            id: monthSwipe
            target: null
            yAxis.enabled: false
            enabled: !root.paging
            property real grab: 0
            property real speed: 0
            property double sampledAt: 0
            property bool canceled: false

            onActiveTranslationChanged: {
                if (!active)
                    return;
                const span = Math.max(1, monthViewport.width);
                root.pageDrag = Util.clamp(grab + activeTranslation.x / span, -0.9, 0.9);
                root.direction = root.pageDrag > 0 ? -1 : 1;
                speed = centroid.velocity.x / span;
                sampledAt = Date.now();
            }
            onActiveChanged: {
                if (active) {
                    grab = page.position.x;
                    root.pageDrag = grab;
                    sampledAt = 0;
                    canceled = false;
                    root.trackingPage = true;
                    page.tracking = true;
                } else {
                    Qt.callLater(() => {
                        if (active)
                            return;
                        const velocity = !canceled && Date.now() - sampledAt < Motion.velocityTimeout ? speed : 0;
                        const projected = root.pageDrag + Util.clamp(velocity * Motion.flickTime, -0.18, 0.18);
                        if (!canceled && projected * -root.direction > 0.24) {
                            root.paging = true;
                            root.pageTarget = -root.direction;
                        }
                        page.tracking = false;
                        root.trackingPage = false;
                        page.carryVelocity(Qt.vector4d(Util.clamp(velocity, -5, 5), 0, 0, 0));
                    });
                }
            }
            onCanceled: canceled = true
        }

        Item {
            anchors.fill: parent
            transform: MotionStretch {
                origin: Qt.point(monthViewport.width / 2, monthViewport.height / 2)
                velocity: Qt.point(page.velocity.x * monthViewport.width, 0)
                amount: Motion.panelStretch
            }

            DayGrid {
                days: root.cells
                x: page.position.x * monthViewport.width
            }

            DayGrid {
                days: root.incomingCells
                x: (page.position.x + root.direction) * monthViewport.width
            }
        }

    }

    Column {
        id: weekGutter
        x: 0
        y: monthViewport.y
        width: root.gutter
        spacing: 0
        opacity: 1 - Motion.reveal(Math.abs(page.position.x), 0.05, 0.35)

        Repeater {
            model: root.weeks

            delegate: Text {
                required property var modelData
                width: weekGutter.width
                height: root.dayHeight
                text: modelData > 0 ? modelData : ""
                color: Theme.m3OnSurfaceVariant
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

    Rectangle {
        x: root.gutter - 1
        y: weekdays.y
        width: 1
        height: monthViewport.y + monthViewport.height - weekdays.y
        color: Theme.line
        opacity: 0.5
    }
}
