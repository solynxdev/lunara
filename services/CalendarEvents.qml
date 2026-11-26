pragma Singleton
import Quickshell
import Quickshell.Io
import ".."
import QtQuick

Singleton {
    id: root

    property var events: []
    property bool writing: false
    property bool dirty: false
    property string storageError: ""

    function readEvents(raw) {
        try {
            const data = JSON.parse(raw);
            return Array.isArray(data) ? data.filter(event => event && event.id && event.start && event.end) : [];
        } catch (error) {
            return [];
        }
    }

    function persist() {
        if (writing || !dirty)
            return;
        writing = true;
        dirty = false;
        store.setText(JSON.stringify(events, null, 2) + "\n");
    }

    function replaceEvents(next) {
        events = next;
        dirty = true;
        persist();
    }

    FileView {
        id: store
        path: Config.stateDir + "/calendar-events.json"
        atomicWrites: true
        blockLoading: true
        printErrors: false
        onLoaded: if (!root.writing && !root.dirty) root.events = root.readEvents(text())
        onSaved: {
            root.writing = false;
            root.storageError = "";
            root.persist();
        }
        onSaveFailed: {
            root.writing = false;
            root.dirty = true;
            root.storageError = "Calendar events could not be written to disk.";
        }
    }

    function dateKey(date) {
        return Qt.formatDate(date, "yyyy-MM-dd");
    }

    function today() {
        return dateKey(new Date());
    }

    function dateFromKey(key) {
        const parts = key.split("-").map(Number);
        return new Date(parts[0], parts[1] - 1, parts[2], 12);
    }

    function addDays(key, days) {
        const date = dateFromKey(key);
        date.setDate(date.getDate() + days);
        return dateKey(date);
    }

    function validDate(key) {
        return /^\d{4}-\d{2}-\d{2}$/.test(key) && dateKey(dateFromKey(key)) === key;
    }

    function validTime(value) {
        return /^([01]\d|2[0-3]):[0-5]\d$/.test(value);
    }

    function dayNumber(key) {
        const parts = key.split("-").map(Number);
        return Date.UTC(parts[0], parts[1] - 1, parts[2]) / 86400000;
    }

    function eventsOn(day) {
        const tomorrow = addDays(day, 1);
        const matches = [];
        for (const event of events) {
            const frequency = event.repeat === "daily" ? 1 : event.repeat === "weekly" ? 7 : 0;
            let start = event.start;
            let end = event.end;
            if (frequency) {
                const firstDay = start.slice(0, 10);
                const lastStart = event.repeatUntil && event.repeatUntil < day ? event.repeatUntil : day;
                const periods = Math.floor((dayNumber(lastStart) - dayNumber(firstDay)) / frequency);
                if (periods < 0)
                    continue;
                const shift = periods * frequency;
                start = addDays(firstDay, shift) + start.slice(10);
                end = addDays(end.slice(0, 10), shift) + end.slice(10);
            }
            if (event.allDay ? start <= day && end >= day : start < tomorrow && end > day + "T00:00")
                matches.push(Object.assign({}, event, { occurrenceStart: start, occurrenceEnd: end }));
        }
        return matches.sort((a, b) => Number(b.allDay) - Number(a.allDay)
            || a.occurrenceStart.localeCompare(b.occurrenceStart));
    }

    function saveEvent(draft) {
        const title = draft.title.trim();
        if (!title)
            return "Enter an event title.";
        if (!validDate(draft.startDate) || !validDate(draft.endDate))
            return "Enter dates as YYYY-MM-DD.";
        if (!draft.allDay && (!validTime(draft.startTime) || !validTime(draft.endTime)))
            return "Enter times as HH:MM, using 24-hour time.";

        const start = draft.startDate + (draft.allDay ? "" : "T" + draft.startTime);
        const end = draft.endDate + (draft.allDay ? "" : "T" + draft.endTime);
        if (draft.allDay ? end < start : end <= start)
            return "The event must end after it starts.";
        const repeat = ["daily", "weekly"].includes(draft.repeat) ? draft.repeat : "";
        const repeatUntil = repeat ? String(draft.repeatUntil || "").trim() : "";
        if (repeatUntil && (!validDate(repeatUntil) || repeatUntil < draft.startDate))
            return "Repeat until must be a date on or after the start.";
        if (repeat) {
            const interval = repeat === "daily" ? 1 : 7;
            const days = dayNumber(draft.endDate) - dayNumber(draft.startDate);
            if (days > interval || (days === interval && (draft.allDay || draft.endTime > draft.startTime)))
                return "The event lasts longer than its repeat interval.";
        }

        const event = {
            id: draft.id || Date.now().toString(36) + "-" + Math.random().toString(36).slice(2, 10),
            title: title,
            allDay: draft.allDay,
            start: start,
            end: end,
            repeat: repeat,
            repeatUntil: repeatUntil,
            location: draft.location.trim(),
            notes: draft.notes.trim()
        };
        replaceEvents(events.filter(existing => existing.id !== event.id).concat(event));
        return "";
    }

    function removeEvent(id) {
        replaceEvents(events.filter(event => event.id !== id));
    }
}
