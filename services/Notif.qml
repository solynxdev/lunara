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

    function add(notification) {
        // Keeping the notification tracked stops the server from destroying it
        // before the popup and history have copied what they need.
        notification.tracked = true;

        const actions = [];
        const source = notification.actions || [];
        for (let i = 0; i < source.length; i++)
            actions.push({ identifier: source[i].identifier, text: source[i].text });

        const entry = {
            key: String(Date.now()) + "-" + String(notification.id),
            id: notification.id,
            appName: notification.appName || "",
            appIcon: notification.appIcon || "",
            image: notification.image || "",
            summary: notification.summary || "",
            body: notification.body || "",
            urgency: notification.urgency,
            actions: actions,
            notification: notification,
            at: new Date(),
            read: root.dnd && notification.urgency !== NotificationUrgency.Critical,
            timeout: timeoutFor(notification)
        };

        notification.closed.connect(() => {
            entry.notification = null;
            entry.image = "";
            entry.actions = [];
            if (root.history.includes(entry))
                root.history = root.history.slice();
            IslandState.removeNotification(entry.key);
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
