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
    property bool readFailed: false
    property bool storageReady: false
    property var pendingDraft: null

    function readEvents(raw) {
        try {
            const data = JSON.parse(raw);
            if (!Array.isArray(data) || data.some(event => !event || typeof event.id !== "string"
                    || typeof event.start !== "string" || typeof event.end !== "string"
                    || !validDate(event.start.slice(0, 10)) || !validDate(event.end.slice(0, 10))))
                throw new Error("Invalid calendar data");
            readFailed = false;
            storageError = "";
            return data;
        } catch (error) {
            readFailed = true;
            storageError = "Calendar data could not be read. The original file has been preserved.";
            return events;
        }
    }

    function persist() {
        if (writing || !dirty || readFailed)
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
        watchChanges: true
        preload: true
        onFileChanged: reload()
        blockLoading: true
        printErrors: false
        onLoaded: {
            if (!root.writing && !root.dirty)
                root.events = root.readEvents(text());
            root.storageReady = true;
        }
        onLoadFailed: (error) => {
            root.storageReady = true;
            if (error === FileViewError.FileNotFound) {
                root.readFailed = false;
                if (!root.dirty && !root.writing) {
                    root.events = [];
                    root.storageError = "";
                }
                return;
            }
            root.readFailed = true;
            root.storageError = "Calendar data could not be read. The original file has been preserved.";
        }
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
            const firstDay = event.start.slice(0, 10);
            const lastStart = event.repeatUntil && event.repeatUntil < day ? event.repeatUntil : day;
            const latest = frequency ? Math.floor((dayNumber(lastStart) - dayNumber(firstDay)) / frequency) : 0;
            for (let period = latest; period >= 0; period--) {
                const shift = period * frequency;
                const start = shift ? addDays(firstDay, shift) + event.start.slice(10) : event.start;
                const end = shift ? addDays(event.end.slice(0, 10), shift) + event.end.slice(10) : event.end;
                if (event.allDay ? end < day : end <= day + "T00:00")
                    break;
                if (event.allDay ? start <= day : start < tomorrow)
                    matches.push(Object.assign({}, event, { occurrenceStart: start, occurrenceEnd: end }));
            }
        }
        return matches.sort((a, b) => Number(b.allDay) - Number(a.allDay)
            || a.occurrenceStart.localeCompare(b.occurrenceStart));
    }

    function saveEvent(draft) {
        if (!storageReady || readFailed)
            return storageError || "Loading calendar events. Try again in a moment.";
        const title = draft.title.trim();
        if (!title)
            return "Enter an event title.";
        if (!validDate(draft.startDate) || !validDate(draft.endDate))
            return !validDate(draft.startDate) ? "Start date must use YYYY-MM-DD." : "End date must use YYYY-MM-DD.";
        if (!draft.allDay && (!validTime(draft.startTime) || !validTime(draft.endTime)))
            return !validTime(draft.startTime) ? "Start time must use 24-hour HH:MM." : "End time must use 24-hour HH:MM.";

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
        if (storageReady && !readFailed)
            replaceEvents(events.filter(event => event.id !== id));
    }
}
