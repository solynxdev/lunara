pragma Singleton
import Quickshell
import ".."
import Quickshell.Services.Notifications
import QtQuick

// In-shell notification daemon and history. NotificationServer owns the
// org.freedesktop.Notifications name, so mako must not be running.
Singleton {
    id: root

    property var history: []
    readonly property int unread: history.reduce((count, entry) => count + (entry.read ? 0 : 1), 0)
    readonly property bool dnd: Config.dnd
    readonly property int maxHistory: 60

    function timeoutFor(notification) {
        const fromServer = Number(notification.expireTimeout);
        if (fromServer > 0)
            return Math.max(1800, fromServer);
        return Config.notificationSeconds * 1000;
    }

    function snapshot(notification, state) {
        const actions = [];
        const source = notification.actions || [];
        for (let i = 0; i < source.length; i++)
            actions.push({ identifier: source[i].identifier, text: source[i].text });

        return {
            key: state.key,
            id: notification.id,
            appName: notification.appName || "",
            appIcon: notification.appIcon || "",
            image: notification.image || "",
            summary: notification.summary || "",
            body: notification.body || "",
            urgency: notification.urgency,
            actions: actions,
            notification: notification,
            at: state.at,
            read: state.read,
            timeout: timeoutFor(notification)
        };

    }

    function add(notification) {
        notification.tracked = true;
        if (history.some(entry => entry.notification === notification))
            return;
        const state = { key: String(Date.now()) + "-" + notification.id, at: new Date(), read: false };
        const entry = snapshot(notification, state);
        const refresh = () => {
            const previous = root.history.find(item => item.notification === notification);
            if (!previous)
                return;
            const updated = root.snapshot(notification, previous);
            root.history = root.history.map(item => item === previous ? updated : item);
            IslandState.replaceNotification(previous, updated);
        };
        const schedule = () => Qt.callLater(refresh);
        notification.summaryChanged.connect(schedule);
        notification.bodyChanged.connect(schedule);
        notification.appNameChanged.connect(schedule);
        notification.appIconChanged.connect(schedule);
        notification.imageChanged.connect(schedule);
        notification.actionsChanged.connect(schedule);
        notification.urgencyChanged.connect(schedule);
        notification.expireTimeoutChanged.connect(schedule);
        notification.closed.connect(() => {
            root.history = root.history.map(item => item.key === state.key
                ? Object.assign({}, item, { notification: null, image: "", actions: [] }) : item);
            IslandState.removeNotification(state.key);
        });

        const oldest = history.length >= maxHistory ? history[maxHistory - 1] : null;
        history = [entry].concat(history).slice(0, maxHistory);
        if (oldest && oldest.notification)
            oldest.notification.expire();
        if (!notification.lastGeneration)
            IslandState.pushNotification(entry);
    }

    function dismiss(entry) {
        if (!entry)
            return;
        const notification = entry.notification;
        if (notification) {
            try {
                notification.dismiss();
            } catch (error) {
                // Already expired; the history copy is still valid.
            }
        }
        history = history.filter((item) => item.key !== entry.key);
        IslandState.removeNotification(entry.key);
    }

    function invoke(entry, identifier) {
        if (!entry || !entry.notification)
            return;
        const actions = entry.notification.actions || [];
        for (let i = 0; i < actions.length; i++) {
            if (actions[i].identifier === identifier) {
                actions[i].invoke();
                break;
            }
        }
        IslandState.removeNotification(entry.key);
    }

    function clearAll() {
        const items = history.slice();
        for (let i = 0; i < items.length; i++) {
            if (items[i].notification) {
                try {
                    items[i].notification.dismiss();
                } catch (error) {}
            }
        }
        history = [];
        IslandState.clearAlerts();
    }

    function markAllRead() {
        for (let i = 0; i < history.length; i++)
            history[i].read = true;
        history = history.slice();
    }

    function read(entry) {
        if (!entry || entry.read)
            return;
        entry.read = true;
        history = history.slice();
    }

    function toggleDnd() {
        Config.toggleValue("dnd");
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        actionsSupported: true
        imageSupported: true

        onNotification: (notification) => root.add(notification)
    }
}
