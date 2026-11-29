import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import QtQuick

Scope {
    id: shell

    property bool stopping: false
    Timer {
        id: stopTimer
        interval: 80
        onTriggered: Qt.quit()
    }

    Binding {
        target: Quickshell
        property: "watchFiles"
        value: !Lock.active && !shell.stopping
    }

    Connections {
        target: Config
        function onSaveFailed() { Ui.showToast("Could not save settings"); }
    }

    readonly property var outputAudio: Pipewire.defaultAudioSink?.audio ?? null
    property bool audioReady: false

    PwObjectTracker { objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : [] }

    Timer {
        running: true
        interval: Motion.osd
        onTriggered: shell.audioReady = true
    }

    Connections {
        target: shell.outputAudio
        function onVolumeChanged() { volumeFeedback.restart(); }
        function onMutedChanged() { volumeFeedback.restart(); }
    }

    Timer {
        id: volumeFeedback
        interval: Motion.instant
        onTriggered: {
            const audio = shell.outputAudio;
            const screen = Ui.targetScreen("");
            if (!shell.audioReady || !audio || Ui.blocksFeedbackOn(screen))
                return;
            const value = audio.muted ? 0 : audio.volume;
            const icon = Util.volumeIcon(audio.volume, audio.muted);
            const existing = IslandState.osd;
            if (!existing.visible || existing.kind !== "value" || existing.icon !== icon
                    || Math.abs(existing.value - value) > 0.001)
                IslandState.showOsd(icon, audio.muted ? "Muted" : "Volume", value, screen);
        }
    }

    Timer {
        interval: 180
        repeat: true
        triggeredOnStart: true
        running: Config.snowParticles && Config.snowInteractions && !Config.reduceMotion && !Lock.active
            && Hyprland.monitors.values.some(monitor => monitor.lastIpcObject.dpmsStatus !== false
                && monitor.lastIpcObject.disabled !== true && !monitor.activeWorkspace?.hasFullscreen)
        onTriggered: Hyprland.refreshToplevels()
    }

    Variants {
        model: Quickshell.screens
        delegate: Component { WallpaperLayer {} }
    }

    Variants {
        model: Quickshell.screens
        delegate: Component { Island {} }
    }

    Variants {
        model: Quickshell.screens
        delegate: Component { ScreenCorners {} }
    }

    Loader {
        id: wallpaperEditor
        property bool keepDuringExit: false
        active: Ui.wallpaperOpen || keepDuringExit
        sourceComponent: WallpaperPicker {
            onDidOpen: wallpaperEditor.keepDuringExit = true
            onDidClose: Qt.callLater(() => {
                if (!Ui.wallpaperOpen)
                    wallpaperEditor.keepDuringExit = false;
            })
        }
    }
    // Island-hosted surfaces draw inside the notch itself, so there is no
    // per-screen Settings/NotificationCenter/dashboard window any more. Only
    // the click-away scrim is a separate layer, one per monitor.
    Variants {
        model: Quickshell.screens
        delegate: Component { SurfaceBackdrop {} }
    }

    // Session lock. Lock.active is the request (set by IPC, the power menu and
    // the launcher); this object is the compositor's lock. The two are synced
    // explicitly rather than bound because the compositor may release the lock
    // on its own (logind unlock, session end) and that must win over a stale
    // `true` in our state.
    WlSessionLock {
        id: sessionLock

        surface: Component { LockSurface {} }

        onSecureChanged: Lock.secure = secure

        onLockedChanged: {
            if (!locked && Lock.active)
                Lock.forceStop();
        }
    }

    Connections {
        target: Lock

        function onActiveChanged() {
            if (Lock.active && shell.stopping) {
                Lock.forceStop();
            } else if (Lock.active) {
                // Nothing may stay open behind the lock: the fields would keep
                // focus and the island would keep consuming Escape.
                Ui.closeAll();
                IslandState.hideOsd();
                if (!sessionLock.locked)
                    sessionLock.locked = true;
            } else if (sessionLock.locked) {
                sessionLock.locked = false;
            }
        }
    }

    IpcHandler {
        target: "lunara"

        function requestStop(): string {
            if (Lock.active || sessionLock.locked)
                return "locked";
            shell.stopping = true;
            stopTimer.start();
            return "stopping";
        }

        function toggleLauncher() {
            Ui.toggleLauncher();
        }

        function launcher() {
            Ui.toggleLauncher();
        }

        function launchApp(desktopId: string): bool {
            if (Lock.active)
                return false;
            const entry = DesktopEntries.applications.values.find(app => app.id === desktopId && !app.noDisplay);
            if (!entry)
                return false;
            entry.execute();
            return true;
        }

        function close() {
            Ui.closeAll();
        }

        function dashboard() {
            Ui.openDashboard();
        }

        function calendar() {
            Ui.openCalendar("");
        }

        function toggleDashboard() {
            Ui.toggleDashboard();
        }

        function notifications() {
            Ui.openNotifications();
        }

        function toggleNotifications() {
            Ui.toggleNotifications();
        }

        function clearNotifications() {
            Notif.clearAll();
        }

        function readAllNotifications() {
            Notif.markAllRead();
        }

        function toggleDnd() {
            Notif.toggleDnd();
        }

        function acknowledgeCritical() {
            IslandState.acknowledgeCritical();
        }

        function toggleControl() {
            Ui.toggleControl();
        }

        function control() {
            Ui.openControl();
        }

        function settings(tab: string) {
            Ui.openSettings(tab);
        }

        function toggleSettings() {
            Ui.toggleSettings();
        }

        function wallpaperPicker() {
            Ui.openWallpaper();
        }

        function togglePower() {
            Ui.togglePower();
        }

        function clipboard() {
            Ui.toggleClipboard();
        }

        function wallpaperNext() {
            Wallpaper.next();
        }

        function wallpaperPrev() {
            Wallpaper.previous();
        }

        function wallpaperRandom() {
            Wallpaper.random();
        }

        function wallpaperRefresh() {
            Wallpaper.refresh();
        }

        function setWallpaper(path: string) {
            Wallpaper.setPath(path);
        }

        function themeNext() {
            Theme.nextTheme();
            Ui.showToast("Theme · " + Theme.activeName);
        }

        function setTheme(id: string) {
            Config.setTheme(id);
            Theme.selectTheme(id);
            Ui.showToast("Theme · " + Theme.activeName);
        }

        function matugen() {
            Theme.regenerate();
        }

        function volumeUp() {
            const sink = Pipewire.defaultAudioSink;
            if (!sink)
                return;
            sink.audio.volume = Util.clamp(sink.audio.volume + 0.05, 0, 1);
            IslandState.showOsd(Util.volumeIcon(sink.audio.volume, sink.audio.muted), sink.audio.muted ? "Muted" : "Volume", sink.audio.volume);
        }

        function volumeDown() {
            const sink = Pipewire.defaultAudioSink;
            if (!sink)
                return;
            sink.audio.volume = Util.clamp(sink.audio.volume - 0.05, 0, 1);
            IslandState.showOsd(Util.volumeIcon(sink.audio.volume, sink.audio.muted), sink.audio.muted ? "Muted" : "Volume", sink.audio.volume);
        }

        function mute() {
            const sink = Pipewire.defaultAudioSink;
            if (!sink)
                return;
            sink.audio.muted = !sink.audio.muted;
            IslandState.showOsd("\uf026", sink.audio.muted ? "Muted" : "Unmuted",
                sink.audio.muted ? 0 : sink.audio.volume);
        }

        function lock() {
            if (!shell.stopping)
                Lock.lock();
        }

        function reload() {
            // A reload while locked would destroy the only lock surface and
            // leave the compositor locked with no way to authenticate.
            if (Lock.active || shell.stopping)
                return;
            Quickshell.reload(false);
        }
    }
}
