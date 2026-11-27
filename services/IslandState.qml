pragma Singleton
import Quickshell
import ".."
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import QtQuick

// Shared island activity state. One instance feeds every monitor; each island
// decides locally whether it is the focused screen and whether it is hovered.
Singleton {
    id: root

    property var notification: null
    property bool notificationActive: false
    property var notificationQueue: []
    property bool bannerHovered: false
    property int notificationRemaining: 0
    property double notificationDeadline: 0
    property var criticalQueue: []
    // "value" is the volume/brightness-style OSD; "workspace" is the short
    // confirmation shown when the compositor switches workspace.
    property var osd: ({ visible: false, kind: "value", icon: "", label: "",
        value: -1, ws: 0, wsName: "", wsBase: 0, wsGroup: 0, wsLocal: 0, wsSpecial: "",
        screen: "" })
    property int osdTimeout: 1600
    property bool mediaActive: false
    property var mediaPlayer: null
    property string mediaSignature: ""
    property bool mediaHovered: false
    property string mediaScreen: ""
    property bool previewBanner: false

    property int tick: 0

    readonly property bool criticalActive: criticalQueue.length > 0
    readonly property var currentCritical: criticalQueue.length > 0 ? criticalQueue[0] : null
    readonly property real notificationRatio: {
        const now = tick;
        if (!notificationActive || !notification)
            return 0;
        const remaining = bannerHovered ? notificationRemaining : notificationDeadline - Date.now();
        return Util.clamp(remaining / notification.timeout, 0, 1);
    }

    function pushNotification(entry) {
        if (entry.urgency === NotificationUrgency.Critical) {
            criticalQueue = criticalQueue.concat([entry]);
            clearBanners();
            return;
        }
        if (Lock.active || Hyprland.focusedMonitor?.activeWorkspace?.hasFullscreen
                || Ui.notificationsOpen || Config.dnd || !Config.notificationBanners || criticalActive
                || (entry.urgency === NotificationUrgency.Low && !Config.lowPriorityBanners))
            return;
        if (notificationActive)
            notificationQueue = notificationQueue.concat([entry]).slice(-3);
        else
            presentNotification(entry);
    }

    function presentNotification(entry) {
        notifyTimer.stop();
        notification = entry;
        notificationActive = true;
        notificationRemaining = entry.timeout;
        notificationDeadline = Date.now() + entry.timeout;
        if (!bannerHovered)
            notifyTimer.start();
        tick++;
    }

    function sampleNotification() {
        if (Lock.active || criticalActive)
            return;
        clearBanners();
        previewBanner = true;
        presentNotification({
            key: "lunara-popup-preview", appName: "Lunara", appIcon: "",
            summary: "Notification preview",
            body: "Move your pointer over this banner to keep it open.",
            urgency: NotificationUrgency.Normal, actions: [], timeout: Config.notificationSeconds * 1000
        });
    }

    function holdNotification(hold) {
        if (bannerHovered === hold)
            return;
        bannerHovered = hold;
        if (!notificationActive)
            return;
        if (hold) {
            notificationRemaining = Math.max(1, notificationDeadline - Date.now());
            notifyTimer.stop();
        } else {
            notificationDeadline = Date.now() + notificationRemaining;
            notifyTimer.restart();
        }
        tick++;
    }

    function dismissNotification() {
        previewBanner = false;
        if (notificationQueue.length > 0) {
            const next = notificationQueue[0];
            notificationQueue = notificationQueue.slice(1);
            presentNotification(next);
            return;
        }
        notifyTimer.stop();
        notification = null;
        notificationActive = false;
        bannerHovered = false;
    }

    function clearBanners() {
        notificationQueue = [];
        dismissNotification();
    }

    function replaceNotification(previous, updated) {
        const wasCritical = previous.urgency === NotificationUrgency.Critical;
        const isCritical = updated.urgency === NotificationUrgency.Critical;
        if (wasCritical !== isCritical) {
            removeNotification(updated.key);
            pushNotification(updated);
            return;
        }
        const replacement = entry => entry.key === updated.key ? updated : entry;
        criticalQueue = criticalQueue.map(replacement);
        notificationQueue = notificationQueue.map(replacement);
        if (notification?.key === updated.key)
            notification = updated;
    }

    function removeNotification(key) {
        notificationQueue = notificationQueue.filter(entry => entry.key !== key);
        if (notification && notification.key === key)
            dismissNotification();
        criticalQueue = criticalQueue.filter(entry => entry.key !== key);
    }

    function clearAlerts() {
        clearBanners();
        criticalQueue = [];
        tick++;
    }

    function acknowledgeCritical() {
        if (criticalQueue.length === 0)
            return;
        const entry = criticalQueue[0];
        Notif.read(entry);
        criticalQueue = criticalQueue.slice(1);
        tick++;
    }

    function showOsd(icon, label, value, screen) {
        if (criticalActive || Lock.active || !Config.systemPopups)
            return;
        root.osdTimeout = Motion.osd;
        root.osd = {
            visible: true,
            kind: "value",
            icon: String(icon || ""),
            label: String(label || ""),
            value: value === undefined ? -1 : Number(value),
            ws: 0,
            wsName: "",
            wsBase: 0,
            wsGroup: 0,
            wsLocal: 0, wsSpecial: "",
            screen: screen ? String(screen) : ""
        };
        osdTimer.restart();
    }

    // Shorter than the volume OSD: this is a confirmation, not a setting being
    // adjusted. Repeating the call retargets the same pill, so fast workspace
    // switching updates the number instead of re-morphing the island.
    // `slot` is the position inside the ten-slot group, `base` the absolute id
    // of slot 1 in that group, `group` the group number.
    function showWorkspace(slot, name, screen, base, group, special, previousLocal) {
        if (criticalActive || Lock.active || !Config.showWorkspaces)
            return;
        root.osdTimeout = Motion.fast + 780;
        root.osd = {
            visible: true,
            kind: "workspace",
            icon: "",
            label: "Workspace",
            value: -1,
            ws: Number(slot) || 0,
            wsName: String(name || ""),
            wsBase: Number(base) || 0,
            wsGroup: Number(group) || 0,
            wsLocal: (Number(group) - 1) * 10 + (Number(slot) || 0),
            wsPreviousLocal: previousLocal || 0,
            wsSpecial: special || "",
            screen: screen ? String(screen) : ""
        };
        osdTimer.restart();
    }

    function hideOsd() {
        root.osdTimeout = Motion.osd;
        root.osd = { visible: false, kind: "value", icon: "", label: "",
            value: -1, ws: 0, wsName: "", wsBase: 0, wsGroup: 0, wsLocal: 0, wsSpecial: "",
            screen: "" };
    }

    function showMedia(player, screen) {
        if (!player || (!player.isPlaying && !player.trackTitle) || !Config.mediaBanners || !Config.showMedia
                || Lock.active || criticalActive || Ui.blocksFeedbackOn(screen))
            return;
        const signature = [player.dbusName || player.identity || "", player.uniqueId ?? "", player.trackTitle || "",
            player.trackArtist || "", player.trackAlbum || ""].join("\u001f");
        if (signature === root.mediaSignature)
            return;
        mediaSignature = signature;
        mediaScreen = screen;
        mediaPlayer = player;
        mediaActive = true;
        if (!mediaHovered)
            mediaTimer.restart();
    }

    function holdMedia(hold) {
        if (mediaHovered === hold)
            return;
        mediaHovered = hold;
        if (hold)
            mediaTimer.stop();
        else if (mediaActive)
            mediaTimer.restart();
    }

    function dismissMedia() {
        mediaActive = false;
        mediaPlayer = null;
        mediaHovered = false;
        mediaTimer.stop();
    }

    Connections {
        target: Config
        function onDndChanged() {
            if (Config.dnd)
                root.clearBanners();
            root.showOsd(Config.dnd ? "\uf186" : "\uf0f3",
                Config.dnd ? "Do Not Disturb on" : "Do Not Disturb off", -1);
        }
        function onNotificationBannersChanged() {
            if (!Config.notificationBanners)
                root.clearBanners();
        }
        function onLowPriorityBannersChanged() {
            if (Config.lowPriorityBanners)
                return;
            root.notificationQueue = root.notificationQueue.filter(entry => entry.urgency !== NotificationUrgency.Low);
            if (root.notification && root.notification.urgency === NotificationUrgency.Low)
                root.dismissNotification();
        }
        function onMediaBannersChanged() {
            if (!Config.mediaBanners)
                root.dismissMedia();
        }
        function onSystemPopupsChanged() {
            if (!Config.systemPopups && root.osd.kind === "value")
                root.hideOsd();
        }
        function onShowWorkspacesChanged() {
            if (!Config.showWorkspaces && root.osd.kind === "workspace")
                root.hideOsd();
        }
    }

    Connections {
        target: Ui
        function onNotificationsOpenChanged() {
            if (Ui.notificationsOpen)
                root.clearBanners();
        }
    }

    Connections {
        target: Lock
        function onActiveChanged() {
            if (Lock.active) {
                root.clearBanners();
                root.dismissMedia();
                root.hideOsd();
            }
        }
    }

    Timer {
        id: notifyTimer
        interval: Math.max(1, root.notificationRemaining)
        onTriggered: root.dismissNotification()
    }

    Timer {
        id: osdTimer
        interval: root.osdTimeout
        repeat: false
        onTriggered: root.hideOsd()
    }

    Timer {
        id: mediaTimer
        interval: 5000
        repeat: false
        onTriggered: root.dismissMedia()
    }

    // Drives the notification drain line and critical pulse at 20 Hz.
    Timer {
        interval: 50
        repeat: true
        running: root.notificationActive && !root.bannerHovered
        onTriggered: root.tick++
    }
}
