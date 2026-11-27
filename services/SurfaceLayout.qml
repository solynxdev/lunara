pragma Singleton
import Quickshell
import QtQuick
import ".."

Singleton {
    readonly property var names: ({
        dashboard: "Dashboard",
        island: "Island",
        expanded: "Expanded island"
    })

    function isSurface(scene) { return names[scene] !== undefined; }
    function isStrip(scene) { return scene === "island" || scene === "expanded"; }

    function size(scene) {
        if (scene === "dashboard")
            return Qt.size(840, 496);
        if (scene === "expanded")
            return Qt.size(386, 68);
        return Qt.size(164, Theme.barHeight);
    }

    function scale(scene, screen, draft) {
        return CanvasLayout.state(scene, "@surface", draft, screen).scale;
    }

    function dashboardSize(screen, draft) {
        const content = size("dashboard");
        const factor = scale("dashboard", screen, draft);
        return Qt.size(content.width * factor + 2 * Theme.spaceMedium,
            content.height * factor + Theme.controlHeight + 3 * Theme.gap);
    }

    function order(scene, screen, draft) {
        const layout = draft || CanvasLayout.layoutFor(scene, screen);
        const visible = CanvasLayout.instanceKey(scene, layout).split("|")
            .filter(id => CanvasLayout.state(scene, id, layout).visible);
        const saved = Array.isArray(layout["@surface"]?.order) ? layout["@surface"].order : [];
        const ordered = saved.filter((id, index) => visible.includes(id) && saved.indexOf(id) === index);
        const position = id => CanvasLayout.definition(id, scene).x + CanvasLayout.state(scene, id, layout).x;
        const rest = visible.filter(id => !ordered.includes(id)).sort((a, b) => position(a) - position(b));
        return ordered.concat(rest);
    }

    function stripWidth(scene, id, screen, draft) {
        return CanvasLayout.definition(id, scene).width * CanvasLayout.state(scene, id, draft, screen).scaleX;
    }

    function stripBaseSize(scene, screen, draft) {
        const ids = order(scene, screen, draft);
        const content = ids.reduce((total, id) => total + stripWidth(scene, id, screen, draft), 0);
        const width = Math.max(size(scene).width, content + 2 * Theme.gap + Math.max(0, ids.length - 1) * Theme.spaceXSmall);
        return Qt.size(width, size(scene).height);
    }

    function stripSize(scene, screen, draft) {
        const base = stripBaseSize(scene, screen, draft);
        const state = CanvasLayout.state(scene, "@surface", draft, screen);
        return Qt.size(base.width * state.scaleX, base.height * state.scaleY);
    }

    function custom(scene, screen) {
        return Object.keys(CanvasLayout.layoutFor(scene, screen)).length > 0;
    }

    readonly property int clockHeight: 116
    readonly property int calendarTop: clockHeight + 12
    readonly property int dashboardLeftHeight: 433

    function splitDashboardCalendar(layout) {
        if (layout["@surface"]?.clockCalendarSplit || !layout.panelCalendar)
            return layout;

        const previous = layout.panelCalendar;
        const scale = Util.clamp(previous.scaleY ?? previous.scale ?? 1, 0.55, 1.65);
        const clock = Object.assign({}, previous);
        if (clock.visible === true)
            delete clock.visible;
        const calendar = Object.assign({}, previous, {
            y: (previous.y || 0) + calendarTop * (scale - 1) / size("dashboard").height
        });
        return Object.assign({}, layout, {
            "@surface": Object.assign({}, layout["@surface"], { clockCalendarSplit: true }),
            panelClock: layout.panelClock || clock,
            panelCalendar: calendar
        });
    }

    function definitions(scene) {
        if (scene === "dashboard")
            return [
                tile("panelClock", "Clock", "\uf017", 0, 0, 282, clockHeight, Config.showClock),
                tile("panelCalendar", "Calendar", "\uf133", 0, calendarTop / size(scene).height,
                    282, dashboardLeftHeight - calendarTop, true),
                tile("panelControls", "Quick controls", "\uf1de", 0.35, 0, 544, 140, Config.showNetwork || Config.showVolume),
                tile("panelMedia", "Media player", "\uf001", 0.35, 0.30, 544, 176, Config.showMedia),
                tile("panelNotifications", "Notifications", "\uf0f3", 0.35, 0.68, 544, 96, Config.showNotifications),
                tile("panelWorkspaces", "Workspace carousel", "\uf009", 0, 0.90, 355, 48, Config.showWorkspaces),
                tile("panelSession", "Session", "\uf011", 0.67, 0.90, 272, 48, true),
                tile("panelVolume", "Volume shortcut", "\uf028", 0.50, 0.90, 46, 48, false),
                tile("panelNetwork", "Wi-Fi shortcut", Util.wifiGlyph, 0.55, 0.90, 46, 48, false),
                tile("panelBluetooth", "Bluetooth shortcut", "\uf294", 0.60, 0.90, 46, 48, false),
                tile("panelBattery", "Battery", "\uf240", 0.48, 0.90, 75, 48, Config.showBattery)
            ];
        if (scene === "expanded")
            return [
                tile("panelClock", "Clock", "\uf017", 0.015, 0.10, 104, 54, Config.showClock),
                tile("panelTrack", "Now playing", "\uf001", 0.29, 0.10, 118, 54, Config.showMedia),
                tile("panelVolume", "Volume", "\uf028", 0.61, 0.19, 34, 42, Config.showVolume),
                tile("panelNetwork", "Network", Util.wifiGlyph, 0.70, 0.19, 34, 42, Config.showNetwork),
                tile("panelBattery", "Battery", "\uf240", 0.79, 0.19, 43, 42, Config.showBattery),
                tile("panelNotifications", "Notifications", "\uf0f3", 0.91, 0.19, 34, 42, Config.showNotifications),
                tile("panelBluetooth", "Bluetooth", "\uf294", 0.70, 0.19, 34, 42, false),
                tile("panelSession", "Session", "\uf011", 0.91, 0.19, 34, 42, false)
            ];
        if (scene === "island")
            return [
                tile("panelDashboard", "Open dashboard", "\uf009", 0.02, 0, 34, Theme.barHeight, true),
                tile("panelClock", "Clock", "\uf017", 0.22, 0, 91, Theme.barHeight, Config.showClock),
                tile("panelNotifications", "Notifications", "\uf0f3", 0.02, 0, 34, Theme.barHeight, false),
                tile("panelSession", "Session", "\uf011", 0.79, 0, 32, Theme.barHeight, Config.showPower),
                tile("panelVolume", "Volume", "\uf028", 0.02, 0, 34, Theme.barHeight, false),
                tile("panelNetwork", "Network", Util.wifiGlyph, 0.02, 0, 34, Theme.barHeight, false),
                tile("panelBattery", "Battery", "\uf240", 0.75, 0, 38, Theme.barHeight, false),
                tile("panelTrack", "Now playing", "\uf001", 0.24, 0, 92, Theme.barHeight, false),
                tile("panelBluetooth", "Bluetooth", "\uf294", 0.02, 0, 34, Theme.barHeight, false)
            ];
        return [];
    }

    function tile(id, label, glyph, x, y, width, height, visible) {
        return { id, label, glyph, x, y, width, height, defaultVisible: visible, surface: true };
    }
}
