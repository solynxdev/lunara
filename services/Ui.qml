pragma Singleton
import Quickshell
import Quickshell.Io
import ".."
import Quickshell.Hyprland
import QtQuick

// Overlay state. One singleton so the island, launcher, IPC, and key handlers
// all agree on what is open. OverlayWindow handles the show/close animation.
Singleton {
    id: root

    property bool launcherOpen: false
    property string launcherScreen: ""
    property bool wallpaperOpen: false
    property string editorScene: "desktop"
    property string editorStart: "background"
    property string editorReturn: ""
    property string editorSelection: ""
    property bool editorSpanning: false
    property var desktopEditor: null
    property string wallpaperStageScreen: ""
    property bool wallpaperPreviewPaused: false
    property bool wallpaperPreviewFailed: false
    property string wallpaperMotionScreen: ""
    property string wallpaperReturnTab: ""
    property string wallpaperReturnScreen: ""

    onWallpaperMotionScreenChanged: {
        if (!wallpaperMotionScreen && wallpaperReturnTab)
            Qt.callLater(root.finishWallpaperClose);
    }
    property string desktopSelection: ""
    signal desktopWidgetChosen(string id)
    property bool desktopMenuOpen: false
    property string desktopMenuScreen: ""
    property real desktopMenuX: 0
    property real desktopMenuY: 0
    property string desktopMenuWidget: ""
    property bool desktopMenuSpanning: false
    property bool powerOpen: false
    readonly property bool sessionBusy: sessionProcess.running
    property string sessionError: ""

    function runSessionAction(action, command, closeMenu) {
        if (sessionProcess.running)
            return;
        sessionError = "";
        sessionProcess.action = action;
        sessionProcess.closeMenu = closeMenu;
        sessionProcess.exec(command);
    }

    Process {
        id: sessionProcess
        property string action: ""
        property bool closeMenu: false
        stderr: StdioCollector { id: sessionDiagnostics }
        stdout: StdioCollector { id: sessionOutput }
        onExited: (code) => {
            const output = (sessionDiagnostics.text.trim() || sessionOutput.text.trim()).split("\n").pop();
            if (code !== 0 || (action === "log out" && output !== "ok")) {
                root.sessionError = "Could not " + action + (output ? " · " + output : "");
                if (!Lock.active && !root.powerOpen)
                    root.showToast(root.sessionError);
            } else if (closeMenu) {
                root.closePower();
            }
        }
    }
    property bool settingsOpen: false
    property bool clipboardOpen: false
    property bool notificationsOpen: false
    property bool dashboardOpen: false
    property var workspaceDragOwner: null
    property bool calendarOpen: false
    property string calendarDate: ""
    property string dashboardScreen: ""

    // True while a settings control is recording a shortcut. The island's
    // Escape shortcut must stand down so Esc can cancel the capture instead of
    // closing the whole surface.
    property bool capturingKeys: false

    // Island-hosted surfaces. One surface at a time, on one screen: the island
    // itself grows into the surface instead of a second window appearing.
    // WallpaperPicker stays a separate immersive layer by design.
    property string surfaceScreen: ""
    readonly property string transientSurface: {
        if (root.powerOpen)
            return "power";
        if (root.settingsOpen)
            return "settings";
        if (root.notificationsOpen)
            return "notifications";
        if (root.clipboardOpen)
            return "clipboard";
        if (root.calendarOpen)
            return "calendar";
        return "";
    }

    function surfaceFor(screenName) {
        if (transientSurface && (!surfaceScreen || surfaceScreen === screenName))
            return transientSurface;
        if (dashboardOpen && dashboardScreen === screenName
                && !(wallpaperOpen && requestScreen === screenName))
            return "dashboard";
        return "";
    }

    function dismissSurface(surface) {
        switch (surface) {
        case "dashboard": closeDashboard(); break;
        case "power": closePower(); break;
        case "settings": closeSettings(); break;
        case "notifications": closeNotifications(); break;
        case "clipboard": closeClipboard(); break;
        case "calendar": calendarOpen = false; break;
        default: closeAll();
        }
    }

    // The screen the latest overlay was requested on. Empty means "follow the
    // focused monitor". IPC leaves it empty so overlays open where the user is.
    property string requestScreen: ""

    function targetScreen(screenName) {
        return screenName
            ? String(screenName)
            : (Hyprland.focusedMonitor?.name || Quickshell.screens[0]?.name || "");
    }

    property int launcherIndex: 0
    property string launcherQuery: ""
    readonly property string settingsTab: validSettingsTab(Config.lastSettingsTab)
    readonly property var settingsPages: [
        "appearance", "bar", "launcher", "wallpaper", "wifi", "bluetooth", "lock", "notifications",
        "notifications/popups", "sound", "power", "location", "keybinds", "integrations", "device", "extras", "about"
    ]

    function validSettingsTab(tab) {
        if (settingsPages.includes(tab))
            return tab;
        if (tab.startsWith("integrations/"))
            return Integrations.appList.some(app => tab === "integrations/" + app.id) ? tab : "integrations";
        return "appearance";
    }

    function launcherFor(screenName) {
        return launcherOpen && launcherScreen === screenName;
    }

    function blocksFeedbackOn(screen) {
        return launcherFor(screen) || surfaceFor(screen) !== "" || (wallpaperOpen && requestScreen === screen);
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            const names = Quickshell.screens.map(screen => screen.name);
            if (root.dashboardOpen && !names.includes(root.dashboardScreen))
                root.closeDashboard();
            if (root.transientSurface && root.surfaceScreen && !names.includes(root.surfaceScreen))
                root.dismissSurface(root.transientSurface);
            if (root.launcherOpen && !names.includes(root.launcherScreen))
                root.closeLauncher();
            if (root.requestScreen && !names.includes(root.requestScreen)) {
                root.closeWallpaper();
                root.requestScreen = "";
            }
            if (root.desktopMenuOpen && !names.includes(root.desktopMenuScreen))
                root.closeDesktopMenu();
        }
    }

    function isFullscreenOn(screenName) {
        const wanted = screenName
            ? String(screenName)
            : (Hyprland.focusedMonitor ? String(Hyprland.focusedMonitor.name) : "");
        if (!wanted)
            return false;
        const monitors = Hyprland.monitors.values || [];
        for (let i = 0; i < monitors.length; i++) {
            const monitor = monitors[i];
            if (String(monitor.name) === wanted)
                return !!(monitor.activeWorkspace && monitor.activeWorkspace.hasFullscreen);
        }
        return false;
    }

    function closeAll(keepDashboard) {
        root.wallpaperReturnTab = "";
        root.launcherOpen = false;
        root.wallpaperOpen = false;
        root.closeIslandSurfaces(keepDashboard);
    }

    function closeIslandSurfaces(keepDashboard) {
        root.powerOpen = false;
        root.settingsOpen = false;
        root.clipboardOpen = false;
        root.notificationsOpen = false;
        if (!keepDashboard)
            root.dashboardOpen = false;
        root.calendarOpen = false;
        root.desktopMenuOpen = false;
    }

    function closeLauncher() { root.launcherOpen = false; }
    function closeWallpaper() {
        if (!root.wallpaperOpen)
            return;
        root.wallpaperReturnTab = root.editorReturn;
        root.wallpaperReturnScreen = root.requestScreen;
        root.editorReturn = "";
        root.wallpaperOpen = false;
        if (!root.wallpaperMotionScreen)
            root.finishWallpaperClose();
    }

    function finishWallpaperClose() {
        const returnTab = root.wallpaperReturnTab;
        root.wallpaperReturnTab = "";
        if (returnTab && !root.wallpaperOpen && !root.launcherOpen && !Lock.active)
            root.openSettings(returnTab, root.wallpaperReturnScreen);
    }
    function closePower() { root.powerOpen = false; }
    function closeSettings() { root.settingsOpen = false; }
    function closeClipboard() { root.clipboardOpen = false; }
    function closeNotifications() { root.notificationsOpen = false; }
    function closeDashboard() { root.dashboardOpen = false; }

    function openLauncher(screenName) {
        if (Lock.active)
            return;
        const screen = root.targetScreen(screenName);
        if (!screen || root.launcherFor(screen))
            return;
        root.wallpaperReturnTab = "";
        root.closeIslandSurfaces(false);
        root.launcherScreen = screen;
        root.launcherIndex = 0;
        root.launcherQuery = "";
        root.launcherOpen = true;
    }

    function toggleLauncher(screenName) {
        if (root.launcherFor(root.targetScreen(screenName))) {
            root.closeLauncher();
            return;
        }
        root.openLauncher(screenName);
    }

    function openControl(screenName) { root.openDashboard(screenName); }

    function toggleControl(screenName) { root.toggleDashboard(screenName); }

    function openEditor(scene, screenName, tab, returnTab, widgetId, spanning) {
        if (Lock.active || root.isFullscreenOn(screenName))
            return;
        root.editorReturn = returnTab || (root.settingsOpen ? root.settingsTab : "");
        root.closeAll(true);
        root.requestScreen = root.targetScreen(screenName);
        root.editorScene = scene;
        root.editorStart = tab || (scene === "lock" ? "objects" : "background");
        root.editorSelection = widgetId || "";
        root.editorSpanning = !!spanning;
        root.wallpaperOpen = true;
    }

    function openWallpaper(screenName) {
        root.openEditor("desktop", screenName);
    }

    function openDesktopMenu(screenName, x, y, widgetId, spanning) {
        root.desktopMenuScreen = String(screenName || "");
        root.desktopMenuX = x;
        root.desktopMenuY = y;
        root.desktopMenuWidget = widgetId || "";
        root.desktopMenuSpanning = !!spanning;
        root.desktopMenuOpen = true;
    }

    function closeDesktopMenu() { root.desktopMenuOpen = false; }

    function toggleWallpaper(screenName) {
        if (root.wallpaperOpen) {
            root.closeWallpaper();
            return;
        }
        root.openWallpaper(screenName);
    }

    // Reopening the surface that is already showing on this screen is a no-op:
    // closing and reopening in one tick made the island swallow its own content
    // and the close timer then shrank the window under a live surface.
    function openPower(screenName) {
        if (root.isFullscreenOn(screenName))
            return;
        const name = root.targetScreen(screenName);
        if (screenName)
            root.requestScreen = screenName;
        if (root.powerOpen && root.surfaceScreen === name)
            return;
        root.closeAll(true);
        root.surfaceScreen = name;
        root.powerOpen = true;
    }

    function togglePower(screenName) {
        if (root.powerOpen) {
            root.closePower();
            return;
        }
        root.openPower(screenName);
    }

    function selectSettingsTab(tab) {
        const route = root.validSettingsTab(tab || "");
        if (route !== Config.lastSettingsTab)
            Config.setValue("lastSettingsTab", route);
    }

    function openSettings(tab, screenName) {
        if (root.isFullscreenOn(screenName))
            return;
        const name = root.targetScreen(screenName);
        if (screenName)
            root.requestScreen = screenName;
        if (tab) {
            const route = String(tab).trim().toLowerCase().replace(/>/g, "/")
                .split("/").map(segment => segment.trim()).join("/").replace(/^settings\//, "");
            if (route.startsWith("bar/") && SurfaceLayout.isSurface(route.slice(4))) {
                root.openEditor(route.slice(4), name, "objects", "bar");
                return;
            }
            if (route === "lock/canvas" || route === "wallpaper/canvas") {
                const isLock = route.startsWith("lock/");
                root.openEditor(isLock ? "lock" : "desktop", name, "objects", isLock ? "lock" : "wallpaper");
                return;
            }
            root.selectSettingsTab(route === "system" ? "sound" : route === "temperature" ? "location"
                : route.startsWith("integrations/")
                && !Integrations.appList.some(app => "integrations/" + app.id === route)
                ? "integrations" : route);
        }
        if (!tab && Config.lastSettingsTab !== root.settingsTab)
            root.selectSettingsTab(root.settingsTab);
        if (root.settingsOpen && root.surfaceScreen === name)
            return;
        root.closeAll(true);
        root.surfaceScreen = name;
        root.settingsOpen = true;
    }

    function toggleSettings(screenName) {
        if (root.settingsOpen) {
            root.closeSettings();
            return;
        }
        root.openSettings("", screenName);
    }

    function openClipboard(screenName) {
        if (root.isFullscreenOn(screenName))
            return;
        const name = root.targetScreen(screenName);
        if (screenName)
            root.requestScreen = screenName;
        if (root.clipboardOpen && root.surfaceScreen === name)
            return;
        root.closeAll(true);
        root.surfaceScreen = name;
        root.clipboardOpen = true;
    }

    function toggleClipboard(screenName) {
        if (root.clipboardOpen) {
            root.closeClipboard();
            return;
        }
        root.openClipboard(screenName);
    }

    function openNotifications(screenName) {
        if (root.isFullscreenOn(screenName))
            return;
        const name = root.targetScreen(screenName);
        if (screenName)
            root.requestScreen = screenName;
        Notif.markAllRead();
        if (root.notificationsOpen && root.surfaceScreen === name)
            return;
        root.closeAll(true);
        root.surfaceScreen = name;
        root.notificationsOpen = true;
    }

    function toggleNotifications(screenName) {
        if (root.notificationsOpen) {
            root.closeNotifications();
            return;
        }
        root.openNotifications(screenName);
    }

    function openCalendar(date, screenName) {
        const name = root.targetScreen(screenName);
        if (root.isFullscreenOn(name))
            return;
        root.closeAll(true);
        root.calendarDate = date || CalendarEvents.today();
        root.surfaceScreen = name;
        root.calendarOpen = true;
    }

    function openDashboard(screenName) {
        const name = root.targetScreen(screenName);
        if (root.isFullscreenOn(name))
            return;
        if (root.dashboardOpen && root.dashboardScreen === name)
            return;
        root.closeAll();
        root.dashboardScreen = name;
        root.dashboardOpen = true;
    }

    function toggleDashboard(screenName) {
        if (root.dashboardOpen && root.dashboardScreen === root.targetScreen(screenName)) {
            root.closeDashboard();
            return;
        }
        root.openDashboard(screenName);
    }

    function showOsd(icon, label, value) {
        IslandState.showOsd(icon, label, value);
    }

    function showToast(label) {
        IslandState.showOsd("\uf05a", String(label || ""), -1);
    }
}
