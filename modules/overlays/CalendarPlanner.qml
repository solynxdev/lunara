pragma ComponentBehavior: Bound
import "../.."
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls

Item {
    id: root

    property string screenName: ""
    readonly property int preferredWidth: 900
    readonly property int preferredHeight: 595
    property string selectedDay: Ui.calendarDate || CalendarEvents.today()
    property string viewMode: "month"
    property bool editing: false
    property bool confirmDelete: false
    property string repeatMode: ""
    property var draft: ({})
    property string errorText: ""
    property var previousPage: null
    property var queuedPage: null
    property int pageDirection: 0

    readonly property date selectedDate: CalendarEvents.dateFromKey(selectedDay)
    readonly property string gridStart: firstDay(selectedDay, viewMode)
    readonly property var agenda: CalendarEvents.eventsOn(selectedDay)

    function firstDay(day, mode) {
        const date = CalendarEvents.dateFromKey(day);
        const first = mode === "week" ? date : new Date(date.getFullYear(), date.getMonth(), 1, 12);
        return CalendarEvents.addDays(CalendarEvents.dateKey(first), -((first.getDay() + 6) % 7));
    }

    function choose(day) {
        navigate(day, viewMode);
    }

    function navigate(day, mode) {
        const start = firstDay(day, mode);
        const changingPage = start !== gridStart || mode !== viewMode;
        editing = false;
        if (changingPage && previousPage) {
            queuedPage = { day, mode };
            return;
        }
        queuedPage = null;
        if (changingPage) {
            pageDirection = mode !== viewMode ? 0 : (start < gridStart ? -1 : 1);
            pageMotion.target = Qt.vector4d(0, 0, 0, 0);
            pageMotion.snap();
            previousPage = { start: gridStart, day: selectedDay, mode: viewMode };
        }
        selectedDay = day;
        viewMode = mode;
        if (changingPage)
            pageMotion.target = Qt.vector4d(1, 0, 0, 0);
    }

    function step(direction) {
        const mode = queuedPage ? queuedPage.mode : viewMode;
        const day = queuedPage ? queuedPage.day : selectedDay;
        const date = CalendarEvents.dateFromKey(day);
        if (mode === "week") {
            navigate(CalendarEvents.addDays(day, 7 * direction), mode);
        } else {
            navigate(CalendarEvents.dateKey(new Date(date.getFullYear(), date.getMonth() + direction, 1, 12)), mode);
        }
    }

    MotionSpring {
        id: pageMotion
        target: Qt.vector4d(1, 0, 0, 0)
        response: Motion.gestureResponse
        tolerance: 0.006
        onSettled: {
            root.previousPage = null;
            const next = root.queuedPage;
            root.queuedPage = null;
            if (next)
                Qt.callLater(root.navigate, next.day, next.mode);
        }
    }

    MotionSpring {
        id: editorMotion
        target: Qt.vector4d(root.editing ? 1 : 0, 0, 0, 0)
        response: Motion.controlResponse
        tolerance: 0.005
    }

    function begin(event) {
        draft = event ? {
            id: event.id, title: event.title, allDay: event.allDay,
            startDate: event.start.slice(0, 10), endDate: event.end.slice(0, 10),
            startTime: event.start.slice(11) || "09:00", endTime: event.end.slice(11) || "10:00",
            location: event.location || "", notes: event.notes || "", repeatUntil: event.repeatUntil || ""
        } : { title: "", allDay: false, startDate: selectedDay, endDate: selectedDay,
            startTime: "09:00", endTime: "10:00", location: "", notes: "" };
        confirmDelete = false;
        repeatMode = event ? (event.repeat || "") : "";
        errorText = "";
        editing = true;
        titleField.forceActiveFocus();
    }

    function save() {
        const event = {
            id: draft.id, title: titleField.text, allDay: allDay.checked,
            startDate: startDate.text, endDate: endDate.text,
            startTime: startTime.text, endTime: endTime.text,
            location: locationField.text, notes: notesField.text,
            repeat: root.repeatMode, repeatUntil: repeatUntil.text
        };
        errorText = CalendarEvents.saveEvent(event);
        if (!errorText)
            choose(event.startDate);
    }

    onVisibleChanged: {
        if (visible && Ui.calendarDate) {
            previousPage = null;
            queuedPage = null;
            pageMotion.target = Qt.vector4d(1, 0, 0, 0);
            pageMotion.snap();
            selectedDay = Ui.calendarDate;
            editing = false;
        }
    }

    component Label: Text {
        color: Theme.m3OnSurface
        font.family: Theme.font
        font.pixelSize: Theme.bodySize
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Field: SurfaceInput {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Accessible.name: placeholderText
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.spaceLarge
        spacing: Theme.spaceSmall

        RowLayout {
            Layout.fillWidth: true

            CanvasButton { text: "Dashboard"; onClicked: Ui.openDashboard(root.screenName) }
            Label {
                text: root.viewMode === "month" ? Qt.formatDate(root.selectedDate, "MMMM yyyy")
                    : Qt.formatDate(CalendarEvents.dateFromKey(root.gridStart), "d MMM")
                        + " – " + Qt.formatDate(CalendarEvents.dateFromKey(CalendarEvents.addDays(root.gridStart, 6)), "d MMM yyyy")
                font.pixelSize: Theme.titleSize
                font.weight: Theme.weightSemibold
                Layout.fillWidth: true
                opacity: root.previousPage ? 0.45 + 0.55 * pageMotion.position.x : 1
            }
            CanvasButton { text: "Today"; onClicked: root.choose(CalendarEvents.today()) }
            CanvasButton {
                text: root.viewMode === "month" ? "Week view" : "Month view"
                onClicked: root.navigate(root.selectedDay, root.viewMode === "month" ? "week" : "month")
            }
            CanvasButton { glyph: "\uf060"; Accessible.name: "Previous " + root.viewMode; onClicked: root.step(-1) }
            CanvasButton { glyph: "\uf061"; Accessible.name: "Next " + root.viewMode; onClicked: root.step(1) }
        }

        Label {
            Layout.fillWidth: true
            visible: CalendarEvents.storageError !== ""
            text: CalendarEvents.storageError
            color: Theme.m3Error
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Theme.spaceSmall

            DashboardPanel {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 0

                Item {
                    id: monthViewport
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 210
                    clip: true

                    Loader {
                        active: root.previousPage !== null
                        anchors.fill: parent
                        enabled: false

                        sourceComponent: CalendarDayGrid {
                            start: root.previousPage?.start || root.gridStart
                            mode: root.previousPage?.mode || root.viewMode
                            daySelection: root.previousPage?.day || root.selectedDay
                            opacity: 1 - pageMotion.position.x
                            transform: Translate {
                                x: -root.pageDirection * monthViewport.width * 0.24 * pageMotion.position.x
                            }
                        }
                    }

                    CalendarDayGrid {
                        anchors.fill: parent
                        start: root.gridStart
                        mode: root.viewMode
                        daySelection: root.selectedDay
                        onDayChosen: (day, addEvent) => {
                            root.choose(day);
                            if (addEvent)
                                root.begin(null);
                        }
                        enabled: !root.previousPage
                        opacity: pageMotion.position.x
                        transform: [
                            Scale {
                                origin.x: monthViewport.width / 2
                                origin.y: monthViewport.height / 2
                                xScale: root.pageDirection === 0 ? 0.98 + pageMotion.position.x * 0.02 : 1
                                yScale: xScale
                            },
                            Translate {
                                x: root.pageDirection * monthViewport.width * 0.24 * (1 - pageMotion.position.x)
                            },
                            MotionStretch {
                                origin: Qt.point(monthViewport.width / 2, monthViewport.height / 2)
                                velocity: Qt.point(root.pageDirection * pageMotion.velocity.x * monthViewport.width * 0.24, 0)
                                amount: Motion.panelStretch
                            }
                        ]
                    }
                }
            }

            DashboardPanel {
                Layout.preferredWidth: Math.min(294, root.width * 0.38)
                Layout.fillHeight: true

                Label {
                    Layout.fillWidth: true
                    text: root.editing ? (root.draft.id ? "Edit event" : "New event")
                        : Qt.formatDate(root.selectedDate, "dddd, d MMMM")
                    font.pixelSize: 17
                    font.weight: Theme.weightSemibold
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 180
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        opacity: 1 - editorMotion.position.x
                        visible: opacity > 0 || !root.editing
                        enabled: !root.editing
                        transform: Translate { x: -Theme.spaceMedium * editorMotion.position.x }
                        spacing: Theme.gap

                        CanvasButton { text: "Add event"; glyph: "\uf067"; onClicked: root.begin(null) }

                        ListView {
                            id: agendaList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: Theme.gap
                            model: root.agenda
                            Controls.ScrollBar.vertical: EdgeScrollbar {}
                            populate: Transition {
                                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.contentIn }
                            }
                            add: Transition {
                                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.contentIn }
                            }
                            remove: Transition {
                                NumberAnimation { property: "opacity"; to: 0; duration: Motion.contentOut }
                            }
                            displaced: Transition {
                                NumberAnimation { properties: "x,y"; duration: Motion.normal; easing.type: Motion.easeOut }
                            }

                            delegate: Column {
                                required property var modelData
                                width: agendaList.width - Theme.gap
                                spacing: 3

                                CanvasButton {
                                    width: parent.width
                                    text: parent.modelData.title
                                    onClicked: root.begin(parent.modelData)
                                }
                                Label {
                                    width: parent.width
                                    text: {
                                        const event = parent.modelData;
                                        const start = event.occurrenceStart;
                                        const end = event.occurrenceEnd;
                                        if (event.allDay)
                                            return start === end ? "All day" : start + " – " + end;
                                        const sameDay = start.slice(0, 10) === end.slice(0, 10);
                                        return sameDay ? start.slice(11) + " – " + end.slice(11)
                                            : start.replace("T", " ") + " – " + end.replace("T", " ");
                                    }
                                    font.pixelSize: Theme.captionSize
                                    color: Theme.m3OnSurfaceVariant
                                }
                            }

                            Label {
                                anchors.centerIn: parent
                                visible: agendaList.count === 0
                                text: "No events"
                                color: Theme.m3OnSurfaceVariant
                            }
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        opacity: editorMotion.position.x
                        visible: opacity > 0 || root.editing
                        enabled: root.editing
                        spacing: Theme.spaceXSmall
                        transform: Translate { x: Theme.spaceMedium * (1 - editorMotion.position.x) }

                        Flickable {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            contentWidth: width
                            contentHeight: eventForm.implicitHeight
                            boundsBehavior: Flickable.StopAtBounds
                            Controls.ScrollBar.vertical: EdgeScrollbar {}
                            onVisibleChanged: if (!visible) contentY = 0

                            ColumnLayout {
                                id: eventForm
                                width: parent.width - Theme.gap
                                spacing: Theme.spaceXSmall

                                Field { id: titleField; placeholderText: "Event title"; text: root.draft.title || "" }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Label { text: "All day"; Layout.fillWidth: true }
                                    ToggleSwitch {
                                        id: allDay
                                        accessibleLabel: "All day"
                                        property bool value: !!root.draft.allDay
                                        checked: value
                                        onToggled: value = !value
                                        Connections { target: root; function onDraftChanged() { allDay.value = !!root.draft.allDay; } }
                                    }
                                }
                                Label { text: "Starts"; font.pixelSize: Theme.captionSize }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Field { id: startDate; placeholderText: "Start date (YYYY-MM-DD)"; text: root.draft.startDate || "" }
                                    Field {
                                        id: startTime
                                        visible: !allDay.checked
                                        Layout.maximumWidth: 78
                                        placeholderText: "HH:MM"
                                        Accessible.name: "Start time in 24-hour format"
                                        text: root.draft.startTime || ""
                                    }
                                }
                                Label { text: "Ends"; font.pixelSize: Theme.captionSize }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Field { id: endDate; placeholderText: "End date (YYYY-MM-DD)"; text: root.draft.endDate || "" }
                                    Field {
                                        id: endTime
                                        visible: !allDay.checked
                                        Layout.maximumWidth: 78
                                        placeholderText: "HH:MM"
                                        Accessible.name: "End time in 24-hour format"
                                        text: root.draft.endTime || ""
                                    }
                                }
                                Field { id: locationField; placeholderText: "Location"; text: root.draft.location || "" }
                                Field { id: notesField; placeholderText: "Notes"; text: root.draft.notes || "" }
                                Segmented {
                                    Layout.fillWidth: true
                                    options: [{ value: "", label: "Once" }, { value: "daily", label: "Daily" }, { value: "weekly", label: "Weekly" }]
                                    current: root.repeatMode
                                    onSelected: (value) => root.repeatMode = value
                                }
                                Field {
                                    id: repeatUntil
                                    visible: root.repeatMode !== ""
                                    placeholderText: "Repeat until (optional)"
                                    text: root.draft.repeatUntil || ""
                                }

                            }
                        }

                        Label {
                            Layout.fillWidth: true
                            visible: root.errorText !== ""
                            text: root.errorText
                            color: Theme.m3Error
                            wrapMode: Text.WordWrap
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: Theme.gap
                            CanvasButton { text: "Save"; checked: true; onClicked: root.save() }
                            CanvasButton { text: "Cancel"; onClicked: root.editing = false }
                            CanvasButton {
                                text: root.confirmDelete ? "Confirm delete" : "Delete"
                                visible: !!root.draft.id
                                onClicked: {
                                    if (!root.confirmDelete) {
                                        root.confirmDelete = true;
                                        return;
                                    }
                                    CalendarEvents.removeEvent(root.draft.id);
                                    root.editing = false;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
