pragma Singleton
import Quickshell
import ".."
import QtQuick

Singleton {
    id: root

    readonly property var data: draft || Config.appTheme || ({ enabled: false })
    property var draft: null
    property var saving: null
    property int pendingExport: 0
    property string status: ""

    readonly property bool applying: saveTimer.running || saving !== null || pendingExport > 0
    readonly property var appList: [
        { id: "kitty", label: "kitty" },
        { id: "ghostty", label: "Ghostty" },
        { id: "btop", label: "btop" },
        { id: "cava", label: "cava" },
        { id: "fastfetch", label: "fastfetch" },
        { id: "yazi", label: "Yazi" },
        { id: "nvim", label: "Neovim" },
        { id: "micro", label: "micro" },
        { id: "fish", label: "fish" },
        { id: "gtk", label: "GTK" },
        { id: "nautilus", label: "Nautilus" },
        { id: "zed", label: "Zed" },
        { id: "obsidian", label: "Obsidian" },
        { id: "firefox", label: "Firefox" },
        { id: "zen", label: "Zen" },
        { id: "vesktop", label: "Vesktop" },
        { id: "spicetify", label: "Spicetify" },
        { id: "hyprland", label: "Hyprland" }
    ]

    function option(key, fallback) {
        const value = root.data[key];
        return value === undefined ? fallback : value;
    }

    function appObject(id) {
        const apps = root.data.apps;
        const app = apps && apps[id];
        return app && typeof app === "object" ? app : ({});
    }

    function appValue(id, key, fallback) {
        const value = root.appObject(id)[key];
        return value === undefined ? fallback : value;
    }

    function appEnabled(id) {
        return root.appValue(id, "enabled", true) !== false;
    }

    function write(next) {
        root.draft = next;
        root.status = "Applying…";
        saveTimer.restart();

    }

    function setOption(key, value) {
        const next = Object.assign({}, root.data);
        next[key] = value;
        root.write(next);
    }

    function toggleOption(key) {
        root.setOption(key, !root.option(key, true));
    }

    function setAppValue(id, key, value) {
        const next = Object.assign({}, root.data);
        const apps = Object.assign({}, next.apps || {});
        const app = Object.assign({}, apps[id] || {});
        app[key] = value;
        apps[id] = app;
        next.apps = apps;
        root.write(next);
    }

    function toggleApp(id) {
        root.setAppValue(id, "enabled", !root.appEnabled(id));
    }

    function resetYazi() {
        const next = Object.assign({}, root.data);
        const apps = Object.assign({}, next.apps || {});
        apps.yazi = Object.assign({}, apps.yazi || {}, {
            background: "terminal",
            foreground: "text",
            accent: "accent",
            border: "line",
            selection: "accent",
            borderSymbol: "│"
        });
        next.apps = apps;
        root.write(next);
    }

    Timer {
        id: saveTimer
        interval: 120
        onTriggered: {
            if (root.saving !== null) {
                restart();
                return;
            }
            root.saving = root.draft;
            if (!Config.setValue("appTheme", root.saving)) {
                root.saving = null;
                root.status = "Could not save integration settings";
            }
        }
    }

    Connections {
        target: Theme
        function onExportFinished(code, request) {
            if (root.pendingExport === 0 || request < root.pendingExport)
                return;
            root.pendingExport = 0;
            root.status = code !== 0 ? "App theme export failed (" + code + ")"
                : root.option("enabled", true) ? "App themes updated" : "App themes paused";
        }
    }

    Connections {
        target: Config
        function onSaved() {
            if (root.saving === null)
                return;
            if (root.draft === root.saving)
                root.draft = null;
            root.saving = null;
            if (saveTimer.running)
                return;
            root.pendingExport = Theme.requestIntegrationExport();
        }
        function onSaveFailed() {
            if (root.saving === null)
                return;
            root.saving = null;
            root.status = "Could not save integration settings";
        }
    }
}
