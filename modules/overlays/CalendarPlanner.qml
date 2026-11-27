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
    property string selectedDay: CalendarEvents.today()
    property string viewMode: "month"
    property string visibleDay: CalendarEvents.today()
    property bool editing: false
    property bool confirmDelete: false
    property string repeatMode: ""
    property var draft: ({})
    property string errorText: ""
    property string dateTarget: ""
    property var previousPage: null
    property var queuedPage: null
    property int pageDirection: 1
    property bool verticalPage: false

    readonly property date selectedDate: CalendarEvents.dateFromKey(selectedDay)
    readonly property var currentPage: makePage(visibleDay, viewMode)
    readonly property var agenda: CalendarEvents.eventsOn(selectedDay)

    function makePage(day, mode) {
        const date = CalendarEvents.dateFromKey(day);
        const first = mode === "week" ? date : new Date(date.getFullYear(), date.getMonth(), 1, 12);
        const start = CalendarEvents.addDays(CalendarEvents.dateKey(first), -((first.getDay() + 6) % 7));
        return { anchor: day, mode, start, month: day.slice(0, 7) };
    }

    function titleFor(page) {
        if (page.mode === "month")
            return Qt.formatDate(CalendarEvents.dateFromKey(page.anchor), "MMMM yyyy");
        return Qt.formatDate(CalendarEvents.dateFromKey(page.start), "d MMM") + " – "
            + Qt.formatDate(CalendarEvents.dateFromKey(CalendarEvents.addDays(page.start, 6)), "d MMM yyyy");
    }

    function choose(day) {
        selectedDay = day;
        navigate(day, viewMode);
    }

    function navigate(day, mode) {
        const next = makePage(day, mode);
        if (previousPage) {
            queuedPage = next;
            return;
        }
        const before = currentPage;
        if (before.start !== next.start || mode !== viewMode) {
            verticalPage = mode !== viewMode;
            pageDirection = verticalPage ? (mode === "week" ? 1 : -1) : (next.start < before.start ? -1 : 1);
            pageMotion.target = Qt.vector4d(0, 0, 0, 0);
            pageMotion.snap();
            previousPage = before;
        }
        visibleDay = day;
        viewMode = mode;
        if (previousPage)
            pageMotion.target = Qt.vector4d(1, 0, 0, 0);
    }

    function switchMode() {
        const page = queuedPage || currentPage;
        const mode = page.mode === "month" ? "week" : "month";
        const includesSelection = page.mode === "month" ? selectedDay.slice(0, 7) === page.month
            : selectedDay >= page.start && selectedDay <= CalendarEvents.addDays(page.start, 6);
        navigate(includesSelection ? selectedDay : page.anchor, mode);
    }

    function step(direction) {
        const page = queuedPage || currentPage;
        const date = CalendarEvents.dateFromKey(page.anchor);
        if (page.mode === "week")
            navigate(CalendarEvents.addDays(page.anchor, 7 * direction), page.mode);
        else
            navigate(CalendarEvents.dateKey(new Date(date.getFullYear(), date.getMonth() + direction, 1, 12)), page.mode);
    }

    MotionSpring {
        id: pageMotion
        target: Qt.vector4d(1, 0, 0, 0)
        response: Motion.gestureResponse
        tolerance: 0.004
        onSettled: {
            const next = root.queuedPage;
            root.previousPage = null;
            root.queuedPage = null;
            if (next)
                root.navigate(next.anchor, next.mode);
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
            id: event.id, title: event.title, allDay: event.allDay, series: !!event.repeat,
            startDate: event.start.slice(0, 10), endDate: event.end.slice(0, 10),
            startTime: event.start.slice(11) || "09:00", endTime: event.end.slice(11) || "10:00",
            location: event.location || "", notes: event.notes || "", repeatUntil: event.repeatUntil || ""
        } : { title: "", allDay: false, startDate: selectedDay, endDate: selectedDay,
            startTime: "09:00", endTime: "10:00", location: "", notes: "" };
        confirmDelete = false;
        dateTarget = "";
        repeatMode = event ? (event.repeat || "") : "";
        errorText = "";
        editing = true;
        titleField.forceActiveFocus();
    }

    function formValues() {
        return {
            id: draft.id, title: titleField.text, allDay: allDay.checked, series: draft.series,
            startDate: startDate.text, endDate: endDate.text,
            startTime: startTime.text, endTime: endTime.text,
            location: locationField.text, notes: notesField.text,
            repeat: root.repeatMode, repeatUntil: repeatUntil.text
        };
    }

    function stashDraft() {
        if (editing)
            CalendarEvents.pendingDraft = formValues();
    }

    function closeEditor() {
        CalendarEvents.pendingDraft = null;
        dateTarget = "";
        editing = false;
    }

    function pickDate(day) {
        const values = formValues();
        if (dateTarget === "start") {
            values.startDate = day;
            if (values.endDate < day)
                values.endDate = day;
        } else if (dateTarget === "end") {
            values.endDate = day;
        } else {
            values.repeatUntil = day;
        }
        dateTarget = "";
        draft = values;
        CalendarEvents.pendingDraft = values;
    }

    function save() {
        const event = formValues();
        errorText = CalendarEvents.saveEvent(event);
        if (!errorText) {
            closeEditor();
            choose(event.startDate);
        }
    }

    onVisibleChanged: {
        if (visible && Ui.calendarDate) {
            previousPage = null;
            queuedPage = null;
            pageMotion.target = Qt.vector4d(1, 0, 0, 0);
            pageMotion.snap();
            selectedDay = Ui.calendarDate;
            visibleDay = Ui.calendarDate;
            editing = false;
            const saved = CalendarEvents.pendingDraft;
            if (saved) {
                draft = saved;
                repeatMode = saved.repeat;
                errorText = "";
                confirmDelete = false;
                dateTarget = "";
                editing = true;
            }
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
        onTextEdited: root.stashDraft()
    }

    component DateField: RowLayout {
        id: dateRow
        required property string dateKey
        required property string label
        property alias text: dateInput.text
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        spacing: Theme.spaceXSmall
        Field {
            id: dateInput
            placeholderText: "YYYY-MM-DD"
            Accessible.name: dateRow.label
        }
        CanvasButton {
            glyph: "\uf073"
            quiet: true
            checked: root.dateTarget === dateRow.dateKey
            Accessible.name: "Choose " + dateRow.label.toLowerCase() + " on the calendar"
            onClicked: root.dateTarget = checked ? "" : dateRow.dateKey
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.spaceLarge
        spacing: Theme.spaceSmall

        RowLayout {
            Layout.fillWidth: true

            CanvasButton { text: "Dashboard"; onClicked: Ui.openDashboard(root.screenName) }
            Item {
                id: periodTitle
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.controlHeight
                clip: true

                Repeater {
                    model: 2
                    Label {
                        required property int index
                        readonly property bool outgoing: index === 0
                        readonly property real shift: !root.previousPage ? 0 : root.pageDirection
                            * ((outgoing ? 0 : 1) - pageMotion.position.x)
                        visible: !outgoing || !!root.previousPage
                        width: periodTitle.width
                        height: periodTitle.height
                        x: root.verticalPage ? 0 : shift * width
                        y: root.verticalPage ? shift * height : 0
                        verticalAlignment: Text.AlignVCenter
                        text: root.titleFor(outgoing && root.previousPage ? root.previousPage : root.currentPage)
                        font.pixelSize: Theme.titleSize
                        font.weight: Theme.weightSemibold
                    }
                }
            }
            CanvasButton { text: "Today"; onClicked: root.choose(CalendarEvents.today()) }
            CanvasButton {
                text: root.viewMode === "month" ? "Week view" : "Month view"
                onClicked: root.switchMode()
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
                        active: !!root.previousPage
                        width: monthViewport.width
                        height: monthViewport.height
                        x: root.verticalPage ? 0 : -root.pageDirection * width * pageMotion.position.x
                        y: root.verticalPage ? -root.pageDirection * height * pageMotion.position.x : 0
                        enabled: false

                        sourceComponent: CalendarDayGrid {
                            start: root.previousPage?.start || root.currentPage.start
                            mode: root.previousPage?.mode || root.viewMode
                            calendarMonth: root.previousPage?.month || root.currentPage.month
                            daySelection: root.selectedDay
                        }
                    }

                    CalendarDayGrid {
                        width: monthViewport.width
                        height: monthViewport.height
                        x: root.previousPage && !root.verticalPage
                            ? root.pageDirection * width * (1 - pageMotion.position.x) : 0
                        y: root.previousPage && root.verticalPage
                            ? root.pageDirection * height * (1 - pageMotion.position.x) : 0
                        start: root.currentPage.start
                        mode: root.viewMode
                        calendarMonth: root.currentPage.month
                        daySelection: root.selectedDay
                        onDayChosen: (day, addEvent) => {
                            if (root.editing && root.dateTarget) {
                                root.pickDate(day);
                                return;
                            }
                            root.choose(day);
                            if (addEvent && !root.editing)
                                root.begin(null);
                        }
                        enabled: !root.previousPage
                    }

                }
            }

            DashboardPanel {
                Layout.preferredWidth: Math.min(294, root.width * 0.38)
                Layout.fillHeight: true

                Label {
                    Layout.fillWidth: true
                    text: root.editing ? (root.draft.id ? (root.draft.series ? "Edit series" : "Edit event") : "New event")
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
                        visible: editorMotion.position.x < 1 || !root.editing
                        enabled: !root.editing
                        transform: Translate { x: -parent.width * editorMotion.position.x }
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
                                NumberAnimation { property: "entryOffset"; from: Theme.spaceSmall; to: 0; duration: Motion.contentIn; easing.type: Motion.easeOut }
                            }
                            add: Transition {
                                NumberAnimation { property: "entryOffset"; from: Theme.spaceSmall; to: 0; duration: Motion.contentIn; easing.type: Motion.easeOut }
                            }
                            remove: Transition {
                                NumberAnimation { property: "entryOffset"; to: -Theme.spaceSmall; duration: Motion.contentOut; easing.type: Motion.easeIn }
                            }
                            displaced: Transition {
                                NumberAnimation { properties: "x,y"; duration: Motion.normal; easing.type: Motion.easeOut }
                            }

                            delegate: Column {
                                id: eventRow
                                required property var modelData
                                property real entryOffset: 0
                                transform: Translate { y: eventRow.entryOffset }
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
                        visible: editorMotion.position.x > 0 || root.editing
                        enabled: root.editing
                        spacing: Theme.spaceXSmall
                        transform: Translate { x: parent.width * (1 - editorMotion.position.x) }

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
                                        onToggled: { value = !value; root.stashDraft(); }
                                        Connections { target: root; function onDraftChanged() { allDay.value = !!root.draft.allDay; } }
                                    }
                                }
                                Label { text: "Starts"; font.pixelSize: Theme.captionSize }
                                RowLayout {
                                    Layout.fillWidth: true
                                    DateField { id: startDate; dateKey: "start"; label: "Start date"; text: root.draft.startDate || "" }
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
                                    DateField { id: endDate; dateKey: "end"; label: "End date"; text: root.draft.endDate || "" }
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
                                    onSelected: (value) => { root.repeatMode = value; root.stashDraft(); }
                                }
                                Label {
                                    visible: root.repeatMode !== ""
                                    text: "Repeat until (optional)"
                                    font.pixelSize: Theme.captionSize
                                }
                                DateField {
                                    id: repeatUntil
                                    visible: root.repeatMode !== ""
                                    dateKey: "repeat"
                                    label: "Repeat until"
                                    text: root.draft.repeatUntil || ""
                                }

                            }
                        }

                        Label {
                            Layout.fillWidth: true
                            visible: root.errorText !== "" || root.dateTarget !== "" || !!root.draft.series
                            text: root.errorText || (root.dateTarget ? "Pick a date on the calendar."
                                : "Changes apply to the entire series.")
                            color: root.errorText ? Theme.m3Error : Theme.m3OnSurfaceVariant
                            wrapMode: Text.WordWrap
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: Theme.gap
                            CanvasButton { text: root.draft.series ? "Save series" : "Save"; primary: true; enabled: !CalendarEvents.readFailed; onClicked: root.save() }
                            CanvasButton { text: "Cancel"; onClicked: root.closeEditor() }
                            CanvasButton {
                                text: root.draft.series ? (root.confirmDelete ? "Delete entire series?" : "Delete series")
                                    : root.confirmDelete ? "Delete event?" : "Delete"
                                enabled: !CalendarEvents.readFailed
                                visible: !!root.draft.id
                                onClicked: {
                                    if (!root.confirmDelete) {
                                        root.confirmDelete = true;
                                        return;
                                    }
                                    CalendarEvents.removeEvent(root.draft.id);
                                    root.closeEditor();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
